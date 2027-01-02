// OWNER: Member 4. App shell (contracts/navigation_ui.md §1–2): bottom bar (today · schedule · (+) · my goals ·
// notebook), the title and tabs of the current section above the page, the add sheet and the sync banner
// (offline/error). Look: design/screens 01, 02, 04, 05 (contracts/visual_style.md).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/prayer/prayer_service.dart';
import '../core/sync/sync_engine.dart';
import '../core/ui/leave_guard.dart';
import '../core/ui/nav_sections.dart';
import '../core/ui/shell_strings.dart';
import '../features/ideas/quick_capture_sheet.dart'; // Member 5
import '../features/schedule/schedule_reminders.dart';
import '../features/settings/settings_providers.dart';
import '../shared/theme.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  /// The last tab visited in each section (in memory only).
  final Map<AppSection, String> _lastTab = {};

  /// Wraps the shell's navigator, so that its top page can be looked up.
  final GlobalKey _pageKey = GlobalKey();

  /// True while a page is stacked above the tab's own page: that page keeps its title.
  bool _onSubPage = false;

  bool _onNavigation(NavigationNotification notification) {
    // after the frame: the element tree must not be walked while it is being built
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkTopPage());
    WidgetsBinding.instance.ensureVisualUpdate();
    return false; // keep bubbling (system back handling needs it)
  }

  void _checkTopPage() {
    if (!mounted) return;
    NavigatorState? navigator;
    void visit(Element element) {
      if (navigator != null) return;
      if (element is StatefulElement && element.state is NavigatorState) {
        navigator = element.state as NavigatorState;
        return;
      }
      element.visitChildElements(visit);
    }

    _pageKey.currentContext?.visitChildElements(visit);
    Route<dynamic>? top;
    navigator?.popUntil((route) {
      top = route;
      return true; // stops at the top route: nothing is popped
    });
    final route = top;
    // sheets and dialogs do not change which page is showing
    if (route is! PageRoute) return;
    final onSubPage = !route.isFirst;
    if (onSubPage != _onSubPage) setState(() => _onSubPage = onSubPage);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _warmUp());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(reminderSyncProvider); // new day => fresh reminders
      ref.invalidate(syncConflictsProvider); // the background run may have found one
      _warmUp();
    }
  }

  /// Cache the next 7 days of prayer times (works offline afterwards).
  void _warmUp() {
    if (!mounted) return;
    prayerService.prefetch(DateTime.now(), settings: ref.read(effectiveSettingsProvider));
  }

  Future<void> _openSection(AppSection section) async {
    if (!await confirmLeave(context) || !mounted) return;
    context.go(_lastTab[section] ?? kSectionTabs[section]!.first);
  }

  Future<void> _openAdd() async {
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    final choice = await showModalBottomSheet<_AddChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: light ? Colors.white : theme.colorScheme.surfaceContainer,
      barrierColor: kInk.withAlpha(179),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _AddSheet(),
    );
    if (!mounted || choice == null) return; // dismissed: nothing is written
    // quick capture is a sheet over the page; every other choice leaves it
    if (choice != _AddChoice.idea && (!await confirmLeave(context) || !mounted)) return;
    switch (choice) {
      case _AddChoice.task:
        context.go('/tasks?new=1');
      case _AddChoice.idea:
        await showQuickCaptureSheet(context);
      case _AddChoice.event:
        context.go('/today?new=1');
      case _AddChoice.done:
        context.go('/goals?new=1');
      case _AddChoice.journal:
        context.go('/journal?new=1');
    }
  }

  /// The location of the page on top. `GoRouterState.of` inside a shell does not follow `context.push`
  /// (e.g. ideas → tasks), so the router's own match list is read.
  String _currentPath() => GoRouter.of(context).routerDelegate.currentConfiguration.last.matchedLocation;

  @override
  Widget build(BuildContext context) {
    final path = _currentPath();
    final onboarding = path == '/onboarding';
    final section = sectionFor(path);
    final tab = tabFor(path);
    if (section != null && tab != null) _lastTab[section] = tab;
    ref.watch(reminderSyncProvider); // keeps prayer / class reminders scheduled
    final status = ref.watch(syncStatusProvider).valueOrNull ?? SyncStatus.idle;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final banner = switch (status) {
      SyncStatus.offline => (ShellStrings.syncOffline, Icons.cloud_off_outlined),
      SyncStatus.error => (ShellStrings.syncError, Icons.error_outline),
      _ => null,
    };
    final showBanner = banner != null && !onboarding;
    final hasConflict = ref.watch(syncConflictsProvider).valueOrNull?.isNotEmpty ?? false;
    final showConflict = hasConflict && !onboarding && path != '/quran/read' && path != '/settings/sync-status';
    final tabs = section == null ? const <String>[] : kSectionTabs[section]!;
    // the recitation session and the surah page have their own title and no section tabs (screens 09, 10)
    // the mushaf (contracts/mushaf.md) draws its own bars: no section tabs or bottom bar
    final reading = path == '/quran/read';
    // contracts/hifz_daily.md §0: these screens have their own title and back button
    final hifz = const ['/quran/add', '/quran/mistakes', '/quran/quiz'].contains(path);
    final showTabs = !reading && !hifz && tabs.length > 1 && path != '/quran/today' && !path.startsWith('/quran/surah/');
    final hasHeader = showBanner || showConflict || showTabs;
    // the header already names the tab: the title of the tab's own page is not drawn a second time
    final hidePageTitle = showTabs && path == tab && !_onSubPage;
    final pageTheme = hidePageTitle
        ? theme.copyWith(
            appBarTheme: theme.appBarTheme.copyWith(
              // statistics has no actions, so its bar would be an empty gap
              toolbarHeight: tab == '/stats' ? 0 : 48,
              titleTextStyle: const TextStyle(color: Colors.transparent, fontSize: 14),
            ),
          )
        : theme;

    return Scaffold(
      body: Column(
        children: [
          if (hasHeader)
            Material(
              color: theme.scaffoldBackgroundColor,
              child: SafeArea(
                bottom: false,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (showBanner)
                    Material(
                      color: status == SyncStatus.error ? scheme.errorContainer : scheme.surfaceContainerHighest,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Row(children: [
                          Icon(banner.$2, size: 16),
                          const SizedBox(width: 8),
                          Expanded(child: Text(banner.$1, style: theme.textTheme.bodySmall)),
                          if (status == SyncStatus.error) TextButton(onPressed: syncNow, child: const Text(ShellStrings.syncNow)),
                        ]),
                      ),
                    ),
                  if (showConflict)
                    Material(
                      color: scheme.surfaceContainerHighest,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                        child: Row(children: [
                          const Icon(Icons.call_split, size: 16),
                          const SizedBox(width: 8),
                          Expanded(child: Text(ShellStrings.syncConflict, style: theme.textTheme.bodySmall)),
                          TextButton(onPressed: () => context.push('/settings/sync-status'), child: const Text(ShellStrings.showConflicts)),
                        ]),
                      ),
                    ),
                  if (showTabs)
                    _SectionHeader(
                      title: _sectionTitle(section!),
                      tabs: tabs,
                      selected: tab,
                      onTab: (t) => context.go(t),
                    ),
                ]),
              ),
            ),
          Expanded(
            // the header already covers the status bar: the page's own AppBar must not pad for it again
            child: MediaQuery.removePadding(
              context: context,
              removeTop: hasHeader,
              child: NotificationListener<NavigationNotification>(
                onNotification: _onNavigation,
                // the Theme is always there, so that the pages below keep their state
                child: Theme(data: pageTheme, child: KeyedSubtree(key: _pageKey, child: widget.child)),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: onboarding || reading || hifz ? null : _BottomBar(selected: section, onSection: _openSection, onAdd: _openAdd),
    );
  }
}

String _tabLabel(String path) => switch (path) {
      '/week' => ShellStrings.week,
      '/routines' => ShellStrings.routines,
      '/trips' => ShellStrings.trips,
      '/places' => ShellStrings.places,
      '/goals' => ShellStrings.goals,
      '/quran' => ShellStrings.quran,
      '/sleep' => ShellStrings.sleep,
      '/stats' => ShellStrings.stats,
      '/tasks' => ShellStrings.tasks,
      '/ideas' => ShellStrings.ideas,
      '/journal' => ShellStrings.journal,
      _ => '',
    };

String _sectionTitle(AppSection section) => switch (section) {
      AppSection.today => ShellStrings.today,
      AppSection.schedule => ShellStrings.schedule,
      AppSection.goals => ShellStrings.myGoals,
      AppSection.notebook => ShellStrings.notebook,
    };

/// The section title above its segmented tabs (screens 04, 05).
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.tabs, required this.selected, required this.onTab});
  final String title;
  final List<String> tabs;
  final String? selected;
  final void Function(String) onTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          header: true,
          child: Text(title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface)),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: light ? kTrack : theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(children: [
            for (var i = 0; i < tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(child: _SectionTab(label: _tabLabel(tabs[i]), selected: tabs[i] == selected, onTap: () => onTab(tabs[i]))),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _SectionTab extends StatelessWidget {
  const _SectionTab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? (light ? Colors.white : theme.colorScheme.surface) : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: selected ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// today · schedule · (+) · my goals · notebook. Its own widget because a `NavigationBar` cannot show
/// "nothing selected" (settings), and (+) is an action, not a destination.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.selected, required this.onSection, required this.onAdd});
  final AppSection? selected;
  final void Function(AppSection) onSection;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final light = theme.brightness == Brightness.light;
    final radius = BorderRadius.circular(kButtonRadius);

    Widget item(AppSection s, String label) {
      final active = selected == s;
      final color = active ? (light ? scheme.primary : scheme.onPrimaryContainer) : scheme.onSurfaceVariant;
      return Flexible(
        child: Semantics(
          button: true,
          selected: active,
          child: Material(
            color: active ? (light ? kBrandLight : scheme.primaryContainer) : Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              onTap: () => onSection(s),
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 64, minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: color, fontWeight: active ? FontWeight.w700 : FontWeight.w400)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: light ? Colors.white : scheme.surfaceContainer,
        border: Border(top: BorderSide(color: light ? kTrack : scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            item(AppSection.today, ShellStrings.today),
            item(AppSection.schedule, ShellStrings.schedule),
            IconButton.filled(
              tooltip: ShellStrings.add,
              iconSize: 28,
              style: IconButton.styleFrom(fixedSize: const Size(56, 56), backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary),
              onPressed: onAdd,
              icon: const Icon(Icons.add),
            ),
            item(AppSection.goals, ShellStrings.myGoals),
            item(AppSection.notebook, ShellStrings.notebook),
          ]),
        ),
      ),
    );
  }
}

enum _AddChoice { task, idea, event, done, journal }

/// "What do you want to add?" (screen 02).
class _AddSheet extends StatelessWidget {
  const _AddSheet();

  static const _items = [
    (ShellStrings.addTask, ShellStrings.addTaskHint, _AddChoice.task),
    (ShellStrings.addIdea, ShellStrings.addIdeaHint, _AddChoice.idea),
    (ShellStrings.addEvent, ShellStrings.addEventHint, _AddChoice.event),
    (ShellStrings.addDone, ShellStrings.addDoneHint, _AddChoice.done),
    (ShellStrings.addJournal, ShellStrings.addJournalHint, _AddChoice.journal),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final light = theme.brightness == Brightness.light;
    final radius = BorderRadius.circular(14);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            header: true,
            child: Text(ShellStrings.addTitle, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: scheme.onSurface)),
          ),
          for (final it in _items) ...[
            const SizedBox(height: 10),
            Material(
              color: light ? kCanvas : scheme.surfaceContainerHighest,
              borderRadius: radius,
              child: InkWell(
                borderRadius: radius,
                onTap: () => Navigator.of(context).pop(it.$3),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 60),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(it.$1, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: scheme.onSurface)),
                    const SizedBox(height: 2),
                    Text(it.$2, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
                  ]),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(64, 44), foregroundColor: scheme.onSurfaceVariant),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(ShellStrings.close),
          ),
        ]),
      ),
    );
  }
}
