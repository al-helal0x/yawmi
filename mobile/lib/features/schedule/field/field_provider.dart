// OWNER: Member 4. Riverpod glue of field mode: the snapshot of today (items + contexts) and the writer.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/models.dart';
import '../../../shared/repo.dart';
import '../../../shared/time_utils.dart';
import '../../prayer/prayer_observation_store.dart';
import '../../settings/settings_providers.dart';
import '../day_blocks.dart';
import '../engine/prayer_blocks.dart';
import '../schedule_providers.dart';
import 'field_items.dart';
import 'field_writer.dart';

final fieldSleepLogsProvider = StreamProvider<List<SleepLog>>((ref) => repoOf<SleepLog>().watch());

final fieldWriterProvider = Provider<FieldWriter>((ref) => FieldWriter(
      events: repoOf<CalEvent>(),
      activities: repoOf<Activity>(),
      sleepLogs: repoOf<SleepLog>(),
      settings: repoOf<UserSettings>(),
      observations: openPrayerObservationLog(),
    ));

/// Items of [todayIso] ('YYYY-MM-DD') and what is needed to answer them. Recomputed when any source changes.
final fieldSnapshotProvider = FutureProvider.family<FieldSnapshot, String>((ref, todayIso) async {
  final today = DateTime.parse(todayIso);
  final yesterdayIso = toIsoDate(DateTime(today.year, today.month, today.day - 1));
  final plan = await ref.watch(dayPlanProvider(todayIso).future);
  final yesterday = await ref.watch(dayPlanProvider(yesterdayIso).future);
  final routines = await ref.watch(routinesProvider.future);
  final events = await ref.watch(eventsProvider.future);
  final sleep = await ref.watch(fieldSleepLogsProvider.future);
  final settings = settingsForPrayerDay(ref.watch(effectiveSettingsProvider), plan.prayer);

  final explicit = [for (final b in plan.blocks) if (b is! GeneratedPrayerBlock) b];
  final generated = settings.prayerSettings == null
      ? null
      : computePrayerBlocks(date: today, prayer: plan.prayer, explicit: explicit, windowStart: plan.dayStart, windowEnd: plan.dayEnd, prayerSettings: settings.prayerSettings);

  return buildFieldSnapshot(
    today: today,
    todayBlocks: plan.blocks,
    yesterdayBlocks: yesterday.blocks,
    routines: routines,
    events: events,
    generated: generated,
    prayerToday: plan.prayer,
    prayerYesterday: yesterday.prayer,
    settings: settings,
    sleepLogs: sleep,
    windowEnd: plan.dayEnd,
  );
});
