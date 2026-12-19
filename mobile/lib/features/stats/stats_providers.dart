// OWNER: Member 5. Gathers the live lists and runs the pure `buildStats`.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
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

/// Longest wait for one source (a list stream or one resolved day) before the page goes on without it.
const Duration kStatsSourceTimeout = Duration(seconds: 20);

/// Longest wait for one of the local lists (goals, activities, ...).
const Duration kStatsListTimeout = Duration(seconds: 10);

/// The value of [f], or [fallback] when it fails or does not answer in time: one slow or broken source must
/// never leave the whole dashboard on a spinner or an error (a missing source just shows as "no data").
Future<T> orDefault<T>(Future<T> f, T fallback, {Duration timeout = kStatsSourceTimeout}) async {
  try {
    return await f.timeout(timeout);
  } catch (_) {
    return fallback;
  }
}

/// 0 = current week, -1 = previous week, ...
final statsWeekOffsetProvider = StateProvider<int>((ref) => 0);

final statsDataProvider = FutureProvider.autoDispose<StatsData>((ref) async {
  final settings = ref.watch(effectiveSettingsProvider);
  final offset = ref.watch(statsWeekOffsetProvider);
  // The six lists are requested together (each bounded by kStatsListTimeout), then read.
  final goalsF = orDefault<List<Goal>>(ref.watch(goalsProvider.future), <Goal>[], timeout: kStatsListTimeout);
  final activitiesF = orDefault<List<Activity>>(ref.watch(activitiesProvider.future), <Activity>[], timeout: kStatsListTimeout);
  final sleepLogsF = orDefault<List<SleepLog>>(ref.watch(sleepLogsProvider.future), <SleepLog>[], timeout: kStatsListTimeout);
  final tripsF = orDefault<List<Trip>>(ref.watch(tripsProvider.future), <Trip>[], timeout: kStatsListTimeout);
  final ideasF = orDefault<List<Idea>>(ref.watch(ideasProvider.future), <Idea>[], timeout: kStatsListTimeout);
  final routinesF = orDefault<List<Routine>>(ref.watch(routinesProvider.future), <Routine>[], timeout: kStatsListTimeout);
  final goals = await goalsF;
  final activities = await activitiesF;
  final sleepLogs = await sleepLogsF;
  final trips = await tripsF;
  final ideas = await ideasF;
  final routines = await routinesF;
  // margin_min overrides of the routines (routines without one use the settings' trip_margin_min)
  final routineMargins = <String, int>{for (final r in routines) if (r.deletedAt == null && r.marginMin != null) r.id: r.marginMin!};

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final weekStart = addDays(startOfWeek(today, settings.weekStartDay), offset * 7);

  // Engine-resolved days (resolveDay + computeGaps via the schedule module's provider; read-only use).
  // The days are resolved together and each one is bounded in time: a day that cannot be resolved (error, or prayer
  // times that do not arrive) is simply left out of the time distribution.
  Future<DayEngine?> oneDay(DateTime day) async {
    try {
      final plan = await ref.watch(dayPlanProvider(toIsoDate(day)).future).timeout(kStatsSourceTimeout);
      return DayEngine(date: plan.date, blocks: plan.blocks, dayStart: plan.dayStart, dayEnd: plan.dayEnd, routineMargins: routineMargins);
    } catch (_) {
      return null;
    }
  }

  Future<List<DayEngine>> weekDays(DateTime start) async {
    final all = await Future.wait([for (var i = 0; i < 7; i++) oneDay(addDays(start, i))]);
    final out = <DayEngine>[];
    for (final d in all) {
      if (d != null) out.add(d);
    }
    return out;
  }

  // The previous week is only needed for the commute fallback (no trips): resolve it only then.
  final needsPrevDays = commuteMinutes(trips, weekStart) == 0;
  final weeks = await Future.wait([weekDays(weekStart), if (needsPrevDays) weekDays(addDays(weekStart, -7))]);
  final days = weeks[0];
  final prevDays = needsPrevDays ? weeks[1] : const <DayEngine>[];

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
