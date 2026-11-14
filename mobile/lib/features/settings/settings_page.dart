// OWNER: Member 4. /settings — profile, location, prayer method, reminders, trip tracking, export, sign-out, sync.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/env.dart';
import '../../core/db/repo_bootstrap.dart' show localDatabase;
import '../../core/sync/sync_engine.dart';
import '../auth/auth_controller.dart';
import '../schedule/schedule_reminders.dart';
import 'export_service.dart';
import 'settings_form.dart';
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
  bool _exporting = false;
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
    if (!mounted) return;
    setState(() {
      _tracking = t;
      _prayerReminders = p;
      _prepReminders = r;
      _prefsLoaded = true;
    });
  }

  Future<void> _toggle(String key, bool value, void Function(bool) apply, {bool reminders = false}) async {
    setState(() => apply(value));
    await LocalPrefs.setBool(key, value);
    if (reminders) ref.invalidate(reminderSyncProvider);
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final path = await exportData();
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(SettingsStrings.export),
          content: SelectableText(SettingsStrings.exported(path), textDirection: TextDirection.ltr),
          actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text(SettingsStrings.confirm))],
        ),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(SettingsStrings.exportFailed)));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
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
                // key: rebuild the form when the stored row changes (e.g. arrives from sync)
                SettingsForm(key: ValueKey(settings.updatedAt), initial: settings, onboarding: false, onSaved: () {}),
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
                title(SettingsStrings.trips),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(SettingsStrings.tracking),
                  subtitle: const Text(SettingsStrings.trackingHint),
                  value: _tracking,
                  onChanged: _prefsLoaded ? (v) => _toggle(LocalPrefs.trackingKey, v, (x) => _tracking = x) : null,
                ),
                title(SettingsStrings.data),
                OutlinedButton.icon(
                  onPressed: _exporting ? null : _export,
                  icon: _exporting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_outlined),
                  label: Text(_exporting ? SettingsStrings.exporting : SettingsStrings.export),
                ),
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
                  ),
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
