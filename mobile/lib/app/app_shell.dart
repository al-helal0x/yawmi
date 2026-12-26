// OWNER: Member 4. App shell (contracts/navigation_ui.md §1–2): bottom bar (today · schedule · (+) · my goals ·
// notebook), the tabs of the current section above the page, the add sheet and the sync banner (offline/error).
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

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  /// The last tab visited in each section (in memory only).
  final Map<AppSection, String> _lastTab = {};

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
    final choice = await showModalBottomSheet<_AddChoice>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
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
    final tabs = section == null ? const <String>[] : kSectionTabs[section]!;
    final showTabs = tabs.length > 1;
    final hasHeader = showBanner || showTabs;

    return Scaffold(
      body: Column(
        children: [
          if (hasHeader)
            Material(
              color: scheme.surface,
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
                  if (showTabs)
                    Row(children: [
                      for (final t in tabs)
                        Expanded(child: _SectionTab(label: _tabLabel(t), selected: t == tab, onTap: () => context.go(t))),
                    ]),
                ]),
              ),
            ),
          Expanded(
            // the header already covers the status bar: the page's own AppBar must not pad for it again
            child: MediaQuery.removePadding(context: context, removeTop: hasHeader, child: widget.child),
          ),
        ],
      ),
      bottomNavigationBar: onboarding ? null : _BottomBar(selected: section, onSection: _openSection, onAdd: _openAdd),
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

class _SectionTab extends StatelessWidget {
  const _SectionTab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 3 : 1)),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
    final scheme = Theme.of(context).colorScheme;

    Widget item(AppSection s, IconData icon, IconData activeIcon, String label) {
      final active = selected == s;
      final color = active ? scheme.primary : scheme.onSurfaceVariant;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          child: InkWell(
            onTap: () => onSection(s),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(active ? activeIcon : icon, color: color),
                const SizedBox(height: 4),
                Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: color, fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
              ]),
            ),
          ),
        ),
      );
    }

    return Material(
      color: scheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Row(children: [
          item(AppSection.today, Icons.today_outlined, Icons.today, ShellStrings.today),
          item(AppSection.schedule, Icons.calendar_view_week_outlined, Icons.calendar_view_week, ShellStrings.schedule),
          Expanded(
            child: Center(
              heightFactor: 1,
              child: IconButton.filled(tooltip: ShellStrings.add, iconSize: 28, onPressed: onAdd, icon: const Icon(Icons.add)),
            ),
          ),
          item(AppSection.goals, Icons.flag_outlined, Icons.flag, ShellStrings.myGoals),
          item(AppSection.notebook, Icons.menu_book_outlined, Icons.menu_book, ShellStrings.notebook),
        ]),
      ),
    );
  }
}

enum _AddChoice { task, idea, event, done, journal }

class _AddSheet extends StatelessWidget {
  const _AddSheet();

  static const _items = [
    (Icons.checklist_rtl, ShellStrings.addTask, _AddChoice.task),
    (Icons.lightbulb_outline, ShellStrings.addIdea, _AddChoice.idea),
    (Icons.event_outlined, ShellStrings.addEvent, _AddChoice.event),
    (Icons.task_alt, ShellStrings.addDone, _AddChoice.done),
    (Icons.edit_note, ShellStrings.addJournal, _AddChoice.journal),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final it in _items)
            ListTile(leading: Icon(it.$1), title: Text(it.$2), onTap: () => Navigator.of(context).pop(it.$3)),
        ]),
      ),
    );
  }
}
