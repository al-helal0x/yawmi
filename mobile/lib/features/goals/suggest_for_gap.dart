// OWNER: Member 5. contracts/algorithms.md §3 — must match the web version (M3).
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';

const int _kMinGapMin = 15;
const int _kMaxSuggestionMin = 120;
const int _kMaxResults = 3;
const double _kPreferredBoost = 1.5;

const Set<GoalDomain> _shortGapDomains = {GoalDomain.quran, GoalDomain.reading};
const Set<GoalDomain> _longGapDomains = {GoalDomain.course, GoalDomain.study, GoalDomain.skill};

/// Rounds to the nearest 5 minutes, never exceeding [cap] (so a 17-min gap never yields 20).
int _roundTo5(int minutes, int cap) {
  var r = ((minutes / 5).round()) * 5;
  if (r > cap) r -= 5;
  return r < 5 ? 5 : r;
}

String _reasonAr(Goal g, int remaining) =>
    'متبقي لك $remaining دقيقة من هدف «${g.title}» هذا الأسبوع';

class _Scored {
  _Scored(this.goal, this.remaining, this.score, this.lastActivity);
  final Goal goal;
  final int remaining;
  final double score;
  final DateTime? lastActivity; // null = never => treated as oldest
}

/// Top-3 suggestions for a free gap of [gapMin] minutes.
List<Suggestion> suggestForGap({
  required int gapMin,
  required List<Goal> goals,
  required List<Activity> activities,
  required DateTime weekStart,
}) {
  if (gapMin < _kMinGapMin) return const [];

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
    if (gapMin < 30 && _shortGapDomains.contains(g.domain)) score *= _kPreferredBoost;
    if (gapMin >= 90 && _longGapDomains.contains(g.domain)) score *= _kPreferredBoost;

    DateTime? last;
    for (final a in mine) {
      if (last == null || a.startedAt.isAfter(last)) last = a.startedAt;
    }
    scored.add(_Scored(g, remaining, score, last));
  }

  scored.sort((a, b) {
    final c = b.score.compareTo(a.score);
    if (c != 0) return c;
    // tie: the goal with the oldest (or no) activity first
    if (a.lastActivity == null && b.lastActivity == null) return 0;
    if (a.lastActivity == null) return -1;
    if (b.lastActivity == null) return 1;
    return a.lastActivity!.compareTo(b.lastActivity!);
  });

  return scored.take(_kMaxResults).map((s) {
    final raw = [s.remaining, gapMin, _kMaxSuggestionMin].reduce((a, b) => a < b ? a : b);
    return Suggestion(
      goalId: s.goal.id,
      title: s.goal.title,
      domain: s.goal.domain,
      minutes: _roundTo5(raw, gapMin),
      reason: _reasonAr(s.goal, s.remaining),
    );
  }).toList();
}
