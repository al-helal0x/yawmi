// OWNER: Member 5. Pure weekly-progress maths (no Flutter imports).
import '../../shared/enums.dart';
import '../../shared/models/models.dart';

class GoalProgress {
  const GoalProgress(this.goal, this.doneMin, {this.todayMin = 0});
  final Goal goal;
  /// Minutes done this week.
  final int doneMin;
  /// Minutes done today (local day) — shown on the goal card next to the weekly progress.
  final int todayMin;
  int get target => goal.weeklyTargetMin;
  int get remaining => target - doneMin > 0 ? target - doneMin : 0;
  bool get completed => target > 0 && doneMin >= target;
  /// 0..1 (0 when the goal has no target)
  double get fraction => target <= 0 ? 0 : (doneMin / target).clamp(0.0, 1.0).toDouble();
}

DateTime weekEndOf(DateTime weekStart) => DateTime(weekStart.year, weekStart.month, weekStart.day + 7);

bool isInWeek(DateTime t, DateTime weekStart) {
  final l = t.toLocal();
  return !l.isBefore(weekStart) && l.isBefore(weekEndOf(weekStart));
}

bool _isSameLocalDay(DateTime t, DateTime day) {
  final l = t.toLocal();
  return l.year == day.year && l.month == day.month && l.day == day.day;
}

/// Active, non-deleted goals with minutes of `done` activities this week (and today, local day of [now]).
/// Sorted: active first, then least complete first.
List<GoalProgress> computeProgress(List<Goal> goals, List<Activity> activities, DateTime weekStart, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final out = <GoalProgress>[];
  for (final g in goals) {
    if (g.deletedAt != null) continue;
    final done = activities
        .where((a) => a.deletedAt == null && a.goalId == g.id && a.status == ActivityStatus.done && isInWeek(a.startedAt, weekStart))
        .fold<int>(0, (s, a) => s + a.durationMin);
    final todayMin = activities
        .where((a) => a.deletedAt == null && a.goalId == g.id && a.status == ActivityStatus.done && _isSameLocalDay(a.startedAt, today))
        .fold<int>(0, (s, a) => s + a.durationMin);
    out.add(GoalProgress(g, done, todayMin: todayMin));
  }
  out.sort((a, b) {
    if (a.goal.active != b.goal.active) return a.goal.active ? -1 : 1;
    return a.fraction.compareTo(b.fraction);
  });
  return out;
}
