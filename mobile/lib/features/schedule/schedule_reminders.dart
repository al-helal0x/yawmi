// OWNER: Member 4. Keeps local reminders (prayer + heads-up before classes/work) in sync with the data.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifications/notification_service.dart';
import '../../core/prayer/prayer_logic.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import '../prayer/prayer_providers.dart';
import '../settings/settings_providers.dart';
import 'engine/prayer_blocks.dart';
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
  // Bedtime reminders: a prayer-anchored target needs each night's prayer times (rule S).
  final nights = <String, PrayerDay>{};
  if (bedtimeOn && settings.bedtimePrayer != null) {
    for (var i = 0; i < 7; i++) {
      final iso = toIsoDate(DateTime(now.year, now.month, now.day + i));
      nights[iso] = await ref.watch(prayerDayProvider(iso).future);
    }
  }
  // Phase 4: a heads-up never fires inside a visible generated prayer segment (approximate times: nothing to avoid).
  final quiet = [
    for (final plan in [today, tomorrow])
      if (!isFallbackPrayer(plan.prayer))
        for (final b in plan.blocks)
          if (b is GeneratedPrayerBlock) (start: b.start, end: b.end),
  ];
  await replaceReminders('bedtime', bedtimeOn ? planBedtimeReminders(settings, now, prayerFor: (d) => nights[toIsoDate(d)], quiet: quiet) : const []);
  await replaceReminders('prep', prepOn ? planBlockReminders([...today.blocks, ...tomorrow.blocks], now, quiet: quiet) : const []);
});
