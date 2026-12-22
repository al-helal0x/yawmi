// OWNER: Member 5. Pure weekly-progress maths (no Flutter imports).
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import 'pace.dart' show goalUsesMinutes, goalUsesPages;

class GoalProgress {
  const GoalProgress(this.goal, this.doneMin, {this.todayMin = 0, this.donePages = 0, this.todayPages = 0});
  final Goal goal;
  /// Minutes done this week.
  final int doneMin;
  /// Minutes done today (local day) — shown on the goal card next to the weekly progress.
  final int todayMin;
  /// Pages done this week / today (activities without pages count 0).
  final int donePages;
  final int todayPages;

  bool get usesMinutes => goalUsesMinutes(goal);
  bool get usesPages => goalUsesPages(goal);

  /// Weekly target in minutes (0 for a goal counted only in pages).
  int get target => usesMinutes ? goal.weeklyTargetMin : 0;
  int get remaining => target - doneMin > 0 ? target - doneMin : 0;

  /// Weekly target in pages (0 for a goal counted only in minutes).
  int get targetPages => usesPages ? goal.weeklyTargetPages : 0;
  int get remainingPages => targetPages - donePages > 0 ? targetPages - donePages : 0;

  bool get completed {
    if (!usesPages) return target > 0 && doneMin >= target; // minutes goals: exactly as before
    final minutesOk = target > 0 ? doneMin >= target : true;
    final pagesOk = targetPages > 0 ? donePages >= targetPages : true;
    return (target > 0 || targetPages > 0) && minutesOk && pagesOk;
  }

  /// 0..1 of the minutes target (0 when there is none).
  double get minutesFraction => target <= 0 ? 0 : (doneMin / target).clamp(0.0, 1.0).toDouble();

  /// 0..1 of the pages target (0 when there is none).
  double get pagesFraction => targetPages <= 0 ? 0 : (donePages / targetPages).clamp(0.0, 1.0).toDouble();

  /// The single progress ring: the minutes fraction when there is a minutes target, else the pages fraction.
  /// For a minutes goal this is exactly the old value (0..1, or 0 without a target).
  double get fraction => target > 0 ? minutesFraction : pagesFraction;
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
    final donePages = activities
        .where((a) => a.deletedAt == null && a.goalId == g.id && a.status == ActivityStatus.done && isInWeek(a.startedAt, weekStart))
        .fold<int>(0, (s, a) => s + (a.pages ?? 0));
    final todayPages = activities
        .where((a) => a.deletedAt == null && a.goalId == g.id && a.status == ActivityStatus.done && _isSameLocalDay(a.startedAt, today))
        .fold<int>(0, (s, a) => s + (a.pages ?? 0));
    out.add(GoalProgress(g, done, todayMin: todayMin, donePages: donePages, todayPages: todayPages));
  }
  out.sort((a, b) {
    if (a.goal.active != b.goal.active) return a.goal.active ? -1 : 1;
    return a.fraction.compareTo(b.fraction);
  });
  return out;
}
