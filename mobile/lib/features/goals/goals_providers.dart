// OWNER: Member 5
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import 'goal_progress.dart';
import 'quick_log.dart';

final goalsProvider = StreamProvider<List<Goal>>((ref) => repoOf<Goal>().watch());
final activitiesProvider = StreamProvider<List<Activity>>((ref) => repoOf<Activity>().watch());

/// First day of the current week according to user_settings.week_start_day (default 6 = Saturday).
final weekStartProvider = FutureProvider<DateTime>((ref) async {
  var startDay = 6;
  try {
    final s = await repoOf<UserSettings>().list();
    if (s.isNotEmpty) startDay = s.first.weekStartDay;
  } catch (_) {}
  return startOfWeek(DateTime.now(), startDay);
});

final goalProgressProvider = Provider<AsyncValue<List<GoalProgress>>>((ref) {
  final goals = ref.watch(goalsProvider);
  final acts = ref.watch(activitiesProvider);
  final ws = ref.watch(weekStartProvider);
  if (goals.hasError) return AsyncValue.error(goals.error!, goals.stackTrace ?? StackTrace.empty);
  if (acts.hasError) return AsyncValue.error(acts.error!, acts.stackTrace ?? StackTrace.empty);
  if (!goals.hasValue || !acts.hasValue || !ws.hasValue) return const AsyncValue.loading();
  return AsyncValue.data(computeProgress(goals.value!, acts.value!, ws.value!));
});

/// Quick log for [goal]: `started_at` = [at] (default now), `status = done`, domain = the goal's, `duration_min` = [minutes].
Future<Activity> logActivity(Goal goal, int minutes, {DateTime? at, int? pages}) {
  return repoOf<Activity>().upsert(quickLogActivity(goal, minutes, now: at, pages: pages));
}
