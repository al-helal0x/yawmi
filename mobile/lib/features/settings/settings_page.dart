// OWNER: Member 4. /settings — profile, location, prayer method, reminders, trip tracking, export, sign-out, sync.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/env.dart';
import '../../core/db/repo_bootstrap.dart' show localDatabase;
import '../../core/sync/sync_engine.dart';
import '../auth/auth_controller.dart';
import '../schedule/engine/sleep_targets.dart' show hasBedtimeTarget;
import '../schedule/schedule_reminders.dart';
import '../places/geofence_service.dart' show LocationAccess;
import '../trips/trip_tracker.dart' show setTripTrackingEnabled;
import 'backup/backup_section.dart';
import 'field_mode_section.dart';
import 'prayer_settings_section.dart';
import 'settings_form.dart';
import 'settings_logic.dart';
import 'settings_providers.dart';
import 'settings_strings.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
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
    final stored = ref.watch(userSettingsProvider);
    final settings = stored.valueOrNull ?? kDefaultSettings;
    final status = ref.watch(syncStatusProvider).valueOrNull ?? SyncStatus.idle;
    final email = kIsDemo ? null : ref.watch(authControllerProvider).currentEmail;
    final theme = Theme.of(context);

    Widget title(String t) => Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 6),
          child: Text(t, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text(SettingsStrings.title)),
      body: stored.isLoading && !stored.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                // key: rebuild the form when what it shows changes (e.g. arrives from sync)
                SettingsForm(key: ValueKey(settingsFormKey(settings)), initial: settings, onboarding: false, onSaved: () {}),
                const PrayerSettingsSection(),
                const FieldModeSection(),
                title(SettingsStrings.reminders),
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
                title(SettingsStrings.trips),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(SettingsStrings.tracking),
                  subtitle: const Text(SettingsStrings.trackingHint),
                  value: _tracking,
                  onChanged: _prefsLoaded ? _setTracking : null,
                ),
                const BackupSection(),
                if (!kIsDemo) ...[
                  title(SettingsStrings.sync),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(switch (status) {
                      SyncStatus.idle => Icons.cloud_done_outlined,
                      SyncStatus.syncing => Icons.cloud_sync_outlined,
                      SyncStatus.offline => Icons.cloud_off_outlined,
                      SyncStatus.error => Icons.error_outline,
                    }),
                    title: Text(switch (status) {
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
                  title(SettingsStrings.account),
                  if (email != null) Text('${SettingsStrings.signedInAs}: $email', textDirection: TextDirection.ltr),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _signOut,
                    style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
                    icon: const Icon(Icons.logout),
                    label: const Text(SettingsStrings.signOut),
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  Text(SettingsStrings.demo, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
    );
  }
}
