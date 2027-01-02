// OWNER: Member 4. /settings/<group> — one page per group (contracts/navigation_ui.md §5). The sections are the ones
// the single settings page had; nothing was added or removed.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/env.dart';
import '../../core/db/repo_bootstrap.dart' show localDatabase;
import '../../core/sync/sync_engine.dart';
import '../../core/ui/leave_guard.dart';
import '../auth/auth_controller.dart';
import '../places/geofence_service.dart' show LocationAccess;
import '../schedule/engine/sleep_targets.dart' show hasBedtimeTarget;
import '../schedule/schedule_reminders.dart';
import '../trips/trip_tracker.dart' show setTripTrackingEnabled;
import 'backup/backup_section.dart';
import 'field_mode_section.dart';
import 'location_notice.dart';
import 'prayer_settings_section.dart';
import 'settings_form.dart';
import 'settings_groups.dart';
import 'settings_logic.dart';
import 'settings_providers.dart';
import 'settings_strings.dart';
import 'sync_status_strings.dart';

Widget _title(BuildContext context, String t) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 6),
      child: Text(t, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
    );

class SettingsGroupPage extends ConsumerWidget {
  const SettingsGroupPage({super.key, required this.group});
  final SettingsGroup group;

  String get _name => switch (group) {
        SettingsGroup.account => SettingsStrings.groupAccount,
        SettingsGroup.location => SettingsStrings.groupLocation,
        SettingsGroup.day => SettingsStrings.groupDay,
        SettingsGroup.reminders => SettingsStrings.groupReminders,
        SettingsGroup.appearance => SettingsStrings.groupAppearance,
        SettingsGroup.data => SettingsStrings.groupData,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = ref.watch(userSettingsProvider);
    final settings = stored.valueOrNull ?? kDefaultSettings;

    // key: rebuild the form when a field of this page changes (e.g. arrives from sync)
    Widget form({Widget? header, Widget? beforeSave}) => SettingsForm(
          key: ValueKey(groupSignature(settings, group)),
          initial: settings,
          group: group,
          onSaved: () {},
          header: header,
          beforeSave: beforeSave,
        );

    final List<Widget> children = switch (group) {
      SettingsGroup.account => [form(), const _Account()],
      SettingsGroup.location => [
          form(
            header: LocationNotice(settings: stored.valueOrNull),
            // a global key keeps the card (open or closed, and its draft) when the form is rebuilt
            beforeSave: const _PrayerTimingCard(key: GlobalObjectKey('prayer-settings')),
          ),
        ],
      SettingsGroup.day || SettingsGroup.appearance => [form()],
      SettingsGroup.reminders => const [_Reminders(), FieldModeSection()],
      SettingsGroup.data => [
          if (!kIsDemo) const _Sync(),
          const BackupSection(),
        ],
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (await confirmLeave(context) && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
        body: stored.isLoading && !stored.hasValue
            ? const Center(child: CircularProgressIndicator())
            // these pages scroll their own fields and keep «حفظ» at the bottom
            : SettingsForm.pinsSave(group)
            ? children.single
            // not a lazy list: a field scrolled out of view must keep what was typed in it
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
      ),
    );
  }
}

/// «توقيت الصلوات» (screen 07): the prayer timing section, closed until tapped.
class _PrayerTimingCard extends StatelessWidget {
  const _PrayerTimingCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 10),
      clipBehavior: Clip.antiAlias,
      child: const ExpansionTile(
        shape: Border(),
        collapsedShape: Border(),
        // built while closed: the unsaved draft stays and «leave?» still sees it
        maintainState: true,
        tilePadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Text(SettingsStrings.prayerTiming, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        subtitle: Text(SettingsStrings.prayerTimingHint, style: TextStyle(fontSize: 13)),
        children: [PrayerSettingsSection()],
      ),
    );
  }
}

/// E-mail and sign-out (the name field is the form above).
class _Account extends ConsumerStatefulWidget {
  const _Account();
  @override
  ConsumerState<_Account> createState() => _AccountState();
}

class _AccountState extends ConsumerState<_Account> {
  Future<void> _signOut() async {
    final db = localDatabase;
    final dirty = db == null ? 0 : await db.dirtyCount();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(SettingsStrings.signOutTitle),
        content: Text(dirty > 0 ? SettingsStrings.signOutWarnUnsynced(dirty) : SettingsStrings.signOutWarn),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text(SettingsStrings.cancel)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text(SettingsStrings.confirm)),
        ],
      ),
    );
    if (ok != true) return;
    if (dirty > 0) {
      try {
        await syncNow().timeout(const Duration(seconds: 10)); // last attempt to save pending changes
      } catch (_) {}
    }
    await ref.read(authControllerProvider).signOut();
    await db?.clearAll(); // another account must never see this data
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (kIsDemo) {
      return Padding(padding: const EdgeInsets.only(top: 16), child: Text(SettingsStrings.demo, style: theme.textTheme.bodySmall));
    }
    final email = ref.watch(authControllerProvider).currentEmail;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(context, SettingsStrings.account),
      if (email != null) Text('${SettingsStrings.signedInAs}: $email', textDirection: TextDirection.ltr),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _signOut,
        style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
        icon: const Icon(Icons.logout),
        label: const Text(SettingsStrings.signOut),
      ),
    ]);
  }
}

/// Reminder switches and trip tracking. They save at once, as before.
class _Reminders extends ConsumerStatefulWidget {
  const _Reminders();
  @override
  ConsumerState<_Reminders> createState() => _RemindersState();
}

class _RemindersState extends ConsumerState<_Reminders> {
  bool _tracking = false;
  bool _prayerReminders = true;
  bool _prepReminders = true;
  bool _bedtimeReminder = false;
  bool _prefsLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final t = await LocalPrefs.getBool(LocalPrefs.trackingKey, fallback: false);
    final p = await LocalPrefs.getBool(LocalPrefs.prayerRemindersKey, fallback: true);
    final r = await LocalPrefs.getBool(LocalPrefs.prepRemindersKey, fallback: true);
    final b = await LocalPrefs.getBool(LocalPrefs.bedtimeReminderKey, fallback: false);
    if (!mounted) return;
    setState(() {
      _tracking = t;
      _prayerReminders = p;
      _prepReminders = r;
      _bedtimeReminder = b;
      _prefsLoaded = true;
    });
  }

  Future<void> _toggle(String key, bool value, void Function(bool) apply, {bool reminders = false}) async {
    setState(() => apply(value));
    await LocalPrefs.setBool(key, value);
    if (reminders) ref.invalidate(reminderSyncProvider);
  }

  /// Trip tracking switch: Member 5's tracker owns the permission + geofences; we keep the 15-minute background
  /// geofence task in step with it (scheduled only while tracking is on).
  Future<void> _setTracking(bool on) async {
    setState(() => _tracking = on);
    final access = await setTripTrackingEnabled(on);
    if (on && access != LocationAccess.granted) {
      // no location permission: do not leave tracking "on" without effect
      await setTripTrackingEnabled(false);
      if (!mounted) return;
      setState(() => _tracking = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(SettingsStrings.trackingNeedsLocation)));
      return;
    }
    await updateGeofenceBackground(on);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(effectiveSettingsProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(context, SettingsStrings.reminders),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text(SettingsStrings.prayerReminders),
        value: _prayerReminders,
        onChanged: _prefsLoaded ? (v) => _toggle(LocalPrefs.prayerRemindersKey, v, (x) => _prayerReminders = x, reminders: true) : null,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text(SettingsStrings.prepReminders),
        value: _prepReminders,
        onChanged: _prefsLoaded ? (v) => _toggle(LocalPrefs.prepRemindersKey, v, (x) => _prepReminders = x, reminders: true) : null,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text(SettingsStrings.bedtimeReminder),
        subtitle: !hasBedtimeTarget(settings) ? const Text(SettingsStrings.bedtimeReminderNeedsTarget) : null,
        value: _bedtimeReminder && hasBedtimeTarget(settings),
        onChanged: _prefsLoaded && hasBedtimeTarget(settings) ? (v) => _toggle(LocalPrefs.bedtimeReminderKey, v, (x) => _bedtimeReminder = x, reminders: true) : null,
      ),
      _title(context, SettingsStrings.trips),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text(SettingsStrings.tracking),
        subtitle: const Text(SettingsStrings.trackingHint),
        value: _tracking,
        onChanged: _prefsLoaded ? _setTracking : null,
      ),
    ]);
  }
}

/// Sync state, "sync now" and the link to /settings/sync-status.
class _Sync extends ConsumerWidget {
  const _Sync();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider).valueOrNull ?? SyncStatus.idle;
    final theme = Theme.of(context);
    final waiting = (ref.watch(syncConflictsProvider).valueOrNull?.isNotEmpty ?? false) && status == SyncStatus.idle;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(context, SettingsStrings.sync),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(waiting ? Icons.call_split : switch (status) {
          SyncStatus.idle => Icons.cloud_done_outlined,
          SyncStatus.syncing => Icons.cloud_sync_outlined,
          SyncStatus.offline => Icons.cloud_off_outlined,
          SyncStatus.error => Icons.error_outline,
        }),
        title: Text(waiting ? SyncStatusStrings.conflictWaiting : switch (status) {
          SyncStatus.idle => 'تمت المزامنة',
          SyncStatus.syncing => 'جارٍ المزامنة…',
          SyncStatus.offline => 'لا يوجد اتصال',
          SyncStatus.error => 'تعذّرت المزامنة',
        }),
        subtitle: Text('${SettingsStrings.lastSync}: ${SyncEngine.instance.lastSyncedAt?.toLocal().toString().split('.').first ?? SettingsStrings.never}'),
        trailing: TextButton(onPressed: status == SyncStatus.syncing ? null : () => syncNow(), child: const Text('مزامنة الآن')),
        onTap: () => context.push('/settings/sync-status'),
      ),
      Builder(builder: (_) {
        final reason = syncReasonText(SyncEngine.instance.lastError);
        if (reason == null || status == SyncStatus.idle || status == SyncStatus.syncing) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('السبب التقني:', style: theme.textTheme.bodySmall),
            SelectableText(reason, textDirection: TextDirection.ltr, style: theme.textTheme.bodySmall),
            TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(text: reason)),
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('نسخ السبب'),
            ),
          ]),
        );
      }),
    ]);
  }
}
