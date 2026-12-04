// OWNER: Member 4. Keeps local reminders (prayer + heads-up before classes/work) in sync with the data.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifications/notification_service.dart';
import '../../core/prayer/prayer_logic.dart';
import '../../shared/time_utils.dart';
import '../prayer/prayer_providers.dart';
import '../settings/settings_providers.dart';
import 'schedule_providers.dart';

/// Re-runs whenever prayer times / routines / events change. Invalidate it after changing reminder preferences.
final reminderSyncProvider = FutureProvider<void>((ref) async {
  final now = DateTime.now();
  final todayIso = toIsoDate(now);
  final tomorrowIso = toIsoDate(DateTime(now.year, now.month, now.day + 1));
  final prayerOn = await LocalPrefs.getBool(LocalPrefs.prayerRemindersKey, fallback: true);
  final prepOn = await LocalPrefs.getBool(LocalPrefs.prepRemindersKey, fallback: true);
  final bedtimeOn = await LocalPrefs.getBool(LocalPrefs.bedtimeReminderKey, fallback: false);
  final settings = ref.watch(effectiveSettingsProvider); // re-plan when the bedtime target changes

  final today = await ref.watch(dayPlanProvider(todayIso).future);
  final tomorrow = await ref.watch(dayPlanProvider(tomorrowIso).future);

  // Approximate fallback times must not produce wrong alarms.
  final days = [today.prayer, tomorrow.prayer].where((d) => !isFallbackPrayer(d)).toList();
  await replaceReminders('prayer', prayerOn ? planPrayerReminders(days, now) : const []);
  await replaceReminders('bedtime', bedtimeOn ? planBedtimeReminders(settings, now) : const []);
  await replaceReminders('prep', prepOn ? planBlockReminders([...today.blocks, ...tomorrow.blocks], now) : const []);
});
