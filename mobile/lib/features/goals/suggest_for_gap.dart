// OWNER: Member 5. contracts/algorithms.md §3 — must match the web version (M3).
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/phase4.dart' show kMinGapMin;
import 'habit.dart';
import 'habit_strings.dart';

const int _kMaxSuggestionMin = 120;
const int _kMaxResults = 3;
const double _kPreferredBoost = 1.5;

const Set<GoalDomain> _shortGapDomains = {GoalDomain.quran, GoalDomain.reading};
const Set<GoalDomain> _longGapDomains = {GoalDomain.course, GoalDomain.study, GoalDomain.skill};

/// Nearest 5 minutes (half rounds up), minimum 5 — identical to the web twin (`Math.round(x/5)*5`).
/// The result may exceed the gap by up to 2 minutes (gap 18 -> 20), exactly as contracts/algorithms.md §3 states.
int _roundTo5(int minutes) {
  final r = ((minutes / 5).round()) * 5;
  return r < 5 ? 5 : r;
}

/// Domain name with the Arabic definite article, for the sentence «هدف القراءة».
const Map<GoalDomain, String> _domainWithArticle = {
  GoalDomain.reading: 'القراءة',
  GoalDomain.skill: 'المهارة',
  GoalDomain.quran: 'القرآن',
  GoalDomain.study: 'الدراسة',
  GoalDomain.course: 'الكورس',
  GoalDomain.other: '',
};

String _reasonAr(Goal g, int remaining) {
  final art = _domainWithArticle[g.domain] ?? '';
  final what = art.isNotEmpty ? 'هدف $art' : 'هدف «${g.title}»';
  return 'متبقي لك $remaining دقيقة من $what هذا الأسبوع';
}

class _Scored {
  _Scored(this.goal, this.remaining, this.score, this.lastActivity, this.habit);
  final Goal goal;
  final int remaining;
  final double score;
  final DateTime? lastActivity; // null = never => treated as oldest
  final int habit; // habit_count (0 when [now] is not given)
}

/// Top-3 suggestions for a free gap of [gapMin] minutes.
/// [now] (optional) switches the habit rule on (contracts/phase4_timer_habit.md section 2): without it, or for a goal
/// with no habit, the result is exactly the old one.
List<Suggestion> suggestForGap({
  required int gapMin,
  required List<Goal> goals,
  required List<Activity> activities,
  required DateTime weekStart,
  DateTime? now,
}) {
  if (gapMin < kMinGapMin) return const [];

  final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
  final done = activities.where((a) => a.deletedAt == null && a.status == ActivityStatus.done);

  bool inWeek(Activity a) {
    final s = a.startedAt.toLocal();
    return !s.isBefore(weekStart) && s.isBefore(weekEnd);
  }

  final scored = <_Scored>[];
  for (final g in goals) {
    if (!g.active || g.deletedAt != null || g.weeklyTargetMin <= 0) continue;
    final mine = done.where((a) => a.goalId == g.id).toList();
    final doneMin = mine.where(inWeek).fold<int>(0, (s, a) => s + a.durationMin);
    final remaining = g.weeklyTargetMin - doneMin;
    if (remaining <= 0) continue;

    var score = remaining / g.weeklyTargetMin;
    var habit = 0;
    if (now != null) {
      habit = habitCountOfGoal(activities, g.id, now);
      if (habit > 0) {
        final capped = habit < kHabitMaxCount ? habit : kHabitMaxCount;
        score = score * (1 + 0.1 * capped);
      }
    }
    if (gapMin < 30 && _shortGapDomains.contains(g.domain)) score *= _kPreferredBoost;
    if (gapMin >= 90 && _longGapDomains.contains(g.domain)) score *= _kPreferredBoost;

    DateTime? last;
    for (final a in mine) {
      if (last == null || a.startedAt.isAfter(last)) last = a.startedAt;
    }
    scored.add(_Scored(g, remaining, score, last, habit));
  }

  scored.sort((a, b) {
    final c = b.score.compareTo(a.score);
    if (c != 0) return c;
    // tie: the goal with the oldest (or no) activity first, then by id (same as the web twin)
    final la = a.lastActivity, lb = b.lastActivity;
    if (la == null && lb != null) return -1;
    if (la != null && lb == null) return 1;
    if (la != null && lb != null) {
      final t = la.compareTo(lb);
      if (t != 0) return t;
    }
    return a.goal.id.compareTo(b.goal.id);
  });

  return scored.take(_kMaxResults).map((s) {
    final raw = [s.remaining, gapMin, _kMaxSuggestionMin].reduce((a, b) => a < b ? a : b);
    return Suggestion(
      goalId: s.goal.id,
      title: s.goal.title,
      domain: s.goal.domain,
      minutes: _roundTo5(raw),
      reason: s.habit >= 2 ? HabitStrings.withHabit(_reasonAr(s.goal, s.remaining)) : _reasonAr(s.goal, s.remaining),
    );
  }).toList();
}
