// OWNER: Member 5. Gathers the live lists and runs the pure `buildStats`.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/time_utils.dart';
import '../goals/goals_providers.dart' show activitiesProvider, goalsProvider;
import '../ideas/ideas_providers.dart' show ideasProvider;
import '../schedule/schedule_providers.dart' show dayPlanProvider;
import '../settings/settings_providers.dart' show effectiveSettingsProvider;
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

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final weekStart = addDays(startOfWeek(today, settings.weekStartDay), offset * 7);

  // Engine-resolved days (resolveDay + computeGaps via the schedule module's provider; read-only use).
  final days = <DayEngine>[];
  for (var i = 0; i < 7; i++) {
    try {
      final plan = await ref.watch(dayPlanProvider(toIsoDate(addDays(weekStart, i))).future);
      days.add(DayEngine(date: plan.date, blocks: plan.blocks, gaps: plan.gaps, dayStart: plan.dayStart, dayEnd: plan.dayEnd));
    } catch (_) {
      // a day that cannot be resolved is simply left out of the time distribution
    }
  }

  return buildStats(
    settings: settings,
    goals: goals,
    activities: activities,
    sleepLogs: sleepLogs,
    trips: trips,
    ideas: ideas,
    days: days,
    weekStart: weekStart,
    today: today,
  );
});
