// OWNER: Member 4. /settings — the list of groups, each with a summary of its current values.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/env.dart';
import '../../core/sync/sync_engine.dart';
import '../auth/auth_controller.dart';
import '../schedule/engine/sleep_targets.dart' show hasBedtimeTarget;
import 'location_notice.dart';
import 'settings_groups.dart';
import 'settings_providers.dart';
import 'settings_strings.dart';
import 'sync_status_logic.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  int _reminders = 0;
  bool _bedtime = false;
  bool _tracking = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  /// The switches live in this device's preferences: read again after a group page is closed.
  Future<void> _loadPrefs() async {
    final tracking = await LocalPrefs.getBool(LocalPrefs.trackingKey, fallback: false);
    final prayer = await LocalPrefs.getBool(LocalPrefs.prayerRemindersKey, fallback: true);
    final prep = await LocalPrefs.getBool(LocalPrefs.prepRemindersKey, fallback: true);
    final bedtime = await LocalPrefs.getBool(LocalPrefs.bedtimeReminderKey, fallback: false);
    if (!mounted) return;
    setState(() {
      _tracking = tracking;
      _reminders = [prayer, prep].where((on) => on).length;
      _bedtime = bedtime;
    });
  }

  Future<void> _open(SettingsGroup group) async {
    await context.push(group.path);
    if (mounted) await _loadPrefs();
  }

  @override
  Widget build(BuildContext context) {
    final stored = ref.watch(userSettingsProvider);
    final s = stored.valueOrNull ?? kDefaultSettings;
    final email = kIsDemo ? null : ref.watch(authControllerProvider).currentEmail;
    final status = ref.watch(syncStatusProvider).valueOrNull ?? SyncStatus.idle;
    final conflicts = ref.watch(syncConflictsProvider).valueOrNull?.length ?? 0;
    final data = kIsDemo ? SettingsStrings.backupShort : '${syncStatusWord(status, needsSignIn: false, conflicts: conflicts)} · ${SettingsStrings.backupShort}';

    // screen 06: one white card per group
    Widget tile(SettingsGroup group, String title, String summary) {
      final scheme = Theme.of(context).colorScheme;
      return Card(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(group),
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: scheme.onSurface)),
              const SizedBox(height: 2),
              Text(summary, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
            ]),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(SettingsStrings.title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
      body: stored.isLoading && !stored.hasValue
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                LocationNotice(settings: stored.valueOrNull),
                tile(SettingsGroup.account, SettingsStrings.groupAccount, accountSummary(s, email)),
                tile(SettingsGroup.location, SettingsStrings.groupLocation, locationSummary(s)),
                tile(SettingsGroup.day, SettingsStrings.groupDay, daySummary(s)),
                tile(SettingsGroup.reminders, SettingsStrings.groupReminders,
                    remindersSummary(reminders: _reminders + (_bedtime && hasBedtimeTarget(s) ? 1 : 0), tracking: _tracking, fieldMode: s.fieldMode)),
                tile(SettingsGroup.appearance, SettingsStrings.groupAppearance, appearanceSummary(s)),
                tile(SettingsGroup.data, SettingsStrings.groupData, data),
              ],
            ),
    );
  }
}
