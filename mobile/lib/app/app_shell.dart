// OWNER: Member 4. App shell: bottom bar (today · ideas · goals · journal · more), floating quick-capture
// button, sync status (badge on "more" + banner when offline/error) and the "more" sheet.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/prayer/prayer_service.dart';
import '../core/sync/sync_engine.dart';
import '../core/ui/shell_strings.dart';
import '../features/ideas/quick_capture_sheet.dart'; // Member 5
import '../features/schedule/schedule_reminders.dart';
import '../features/settings/settings_providers.dart';
import '../shared/theme.dart';
import 'env.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  static const _tabs = ['/today', '/ideas', '/goals', '/journal'];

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

  int _indexFor(String path) {
    for (var i = 0; i < _tabs.length; i++) {
      if (path == _tabs[i] || path.startsWith('${_tabs[i]}/')) return i;
    }
    return 4; // week, routines, places, trips, sleep, settings
  }

  void _openMore() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => const _MoreSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    final onboarding = path == '/onboarding';
    ref.watch(reminderSyncProvider); // keeps prayer / class reminders scheduled
    final status = ref.watch(syncStatusProvider).valueOrNull ?? SyncStatus.idle;
    final scheme = Theme.of(context).colorScheme;

    final banner = switch (status) {
      SyncStatus.offline => (ShellStrings.syncOffline, Icons.cloud_off_outlined),
      SyncStatus.error => (ShellStrings.syncError, Icons.error_outline),
      _ => null,
    };

    Widget moreIcon(bool selected) {
      final base = Icon(selected ? Icons.more_horiz : Icons.more_horiz_outlined);
      if (kIsDemo) return base;
      final (color, show) = switch (status) {
        SyncStatus.syncing => (kAccent, true),
        SyncStatus.offline => (scheme.outline, true),
        SyncStatus.error => (scheme.error, true),
        SyncStatus.idle => (kBrand, false),
      };
      return Badge(smallSize: 9, backgroundColor: color, isLabelVisible: show, child: base);
    }

    return Scaffold(
      body: Column(
        children: [
          if (banner != null && !onboarding)
            Material(
              color: status == SyncStatus.error ? scheme.errorContainer : scheme.surfaceContainerHighest,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(children: [
                    Icon(banner.$2, size: 16),
                    const SizedBox(width: 8),
                    Expanded(child: Text(banner.$1, style: Theme.of(context).textTheme.bodySmall)),
                    if (status == SyncStatus.error) TextButton(onPressed: syncNow, child: const Text(ShellStrings.syncNow)),
                  ]),
                ),
              ),
            ),
          Expanded(child: widget.child),
        ],
      ),
      floatingActionButton: onboarding
          ? null
          : FloatingActionButton(
              tooltip: ShellStrings.quickCapture,
              onPressed: () => showQuickCaptureSheet(context),
              child: const Icon(Icons.bolt),
            ),
      bottomNavigationBar: onboarding
          ? null
          : NavigationBar(
              selectedIndex: _indexFor(path),
              onDestinationSelected: (i) {
                if (i == 4) {
                  _openMore();
                } else {
                  context.go(_tabs[i]);
                }
              },
              destinations: [
                const NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: ShellStrings.today),
                const NavigationDestination(icon: Icon(Icons.lightbulb_outline), selectedIcon: Icon(Icons.lightbulb), label: ShellStrings.ideas),
                const NavigationDestination(icon: Icon(Icons.flag_outlined), selectedIcon: Icon(Icons.flag), label: ShellStrings.goals),
                const NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: ShellStrings.journal),
                NavigationDestination(icon: moreIcon(false), selectedIcon: moreIcon(true), label: ShellStrings.more),
              ],
            ),
    );
  }
}

class _MoreSheet extends ConsumerWidget {
  const _MoreSheet();

  static const _items = [
    (Icons.auto_stories_outlined, ShellStrings.quran, '/quran'), // Member 5 owns the page
    (Icons.checklist_rtl, ShellStrings.tasks, '/tasks'), // Member 5 owns the page
    (Icons.calendar_view_week_outlined, ShellStrings.week, '/week'),
    (Icons.repeat, ShellStrings.routines, '/routines'),
    (Icons.place_outlined, ShellStrings.places, '/places'),
    (Icons.route_outlined, ShellStrings.trips, '/trips'),
    (Icons.bedtime_outlined, ShellStrings.sleep, '/sleep'),
    (Icons.insights_outlined, ShellStrings.stats, '/stats'), // Member 5 owns the page
    (Icons.settings_outlined, ShellStrings.settings, '/settings'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider).valueOrNull ?? SyncStatus.idle;
    final (icon, text) = switch (status) {
      SyncStatus.idle => (Icons.cloud_done_outlined, ShellStrings.syncIdle),
      SyncStatus.syncing => (Icons.cloud_sync_outlined, ShellStrings.syncSyncing),
      SyncStatus.offline => (Icons.cloud_off_outlined, ShellStrings.syncOffline),
      SyncStatus.error => (Icons.error_outline, ShellStrings.syncError),
    };
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Icon(kIsDemo ? Icons.science_outlined : icon),
            title: Text(kIsDemo ? ShellStrings.demoMode : text),
            trailing: kIsDemo ? null : TextButton(onPressed: status == SyncStatus.syncing ? null : syncNow, child: const Text(ShellStrings.syncNow)),
          ),
          const Divider(height: 1),
          for (final it in _items)
            ListTile(
              leading: Icon(it.$1),
              title: Text(it.$2),
              onTap: () {
                Navigator.of(context).pop();
                context.go(it.$3);
              },
            ),
        ]),
      ),
    );
  }
}
