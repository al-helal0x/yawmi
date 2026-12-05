// OWNER: Member 5. Gathers the live lists and runs the pure `buildStats`.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/time_utils.dart';
import '../goals/goals_providers.dart' show activitiesProvider, goalsProvider;
import '../ideas/ideas_providers.dart' show ideasProvider;
import '../prayer/prayer_providers.dart' show prayerDayProvider;
import '../schedule/schedule_providers.dart' show dayPlanProvider, routinesProvider;
import '../settings/settings_providers.dart' show effectiveSettingsProvider;
import '../sleep/prayer_lookup.dart';
import '../sleep/sleep_providers.dart' show sleepLogsProvider;
import '../trips/trips_providers.dart' show tripsProvider;
import 'stats_compute.dart';

/// 0 = current week, -1 = previous week, ...
final statsWeekOffsetProvider = StateProvider<int>((ref) => 0);

final statsDataProvider = FutureProvider.autoDispose<StatsData>((ref) async {
  final settings = ref.watch(effectiveSettingsProvider);
  final offset = ref.watch(statsWeekOffsetProvider);
  final goals = await ref.watch(goalsProvider.future);
  final activities = await ref.watch(activitiesProvider.future);
  final sleepLogs = await ref.watch(sleepLogsProvider.future);
  final trips = await ref.watch(tripsProvider.future);
  final ideas = await ref.watch(ideasProvider.future);
  final routines = await ref.watch(routinesProvider.future);
  // margin_min overrides of the routines (routines without one use the settings' trip_margin_min)
  final routineMargins = <String, int>{for (final r in routines) if (r.deletedAt == null && r.marginMin != null) r.id: r.marginMin!};

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final weekStart = addDays(startOfWeek(today, settings.weekStartDay), offset * 7);

  // Engine-resolved days (resolveDay + computeGaps via the schedule module's provider; read-only use).
  Future<List<DayEngine>> weekDays(DateTime start) async {
    final out = <DayEngine>[];
    for (var i = 0; i < 7; i++) {
      try {
        final plan = await ref.watch(dayPlanProvider(toIsoDate(addDays(start, i))).future);
        out.add(DayEngine(date: plan.date, blocks: plan.blocks, dayStart: plan.dayStart, dayEnd: plan.dayEnd, routineMargins: routineMargins));
      } catch (_) {
        // a day that cannot be resolved is simply left out of the time distribution
      }
    }
    return out;
  }

  final days = await weekDays(weekStart);
  // The previous week is only needed for the commute fallback (no trips): resolve it only then.
  final needsPrevDays = commuteMinutes(trips, weekStart) == 0;
  final prevDays = needsPrevDays ? await weekDays(addDays(weekStart, -7)) : const <DayEngine>[];

  // Rule S: a prayer-anchored sleep target needs the prayer times of the nights of the previous + displayed week.
  final prayer = await loadPrayerLookup(
    needed: settings.bedtimePrayer != null || settings.wakePrayer != null,
    from: addDays(weekStart, -8),
    to: addDays(weekStart, 7),
    fetch: (iso) => ref.watch(prayerDayProvider(iso).future),
  );

  return buildStats(
    settings: settings,
    goals: goals,
    activities: activities,
    sleepLogs: sleepLogs,
    trips: trips,
    ideas: ideas,
    days: days,
    prevDays: prevDays,
    prayer: prayer,
    weekStart: weekStart,
    today: today,
  );
});
