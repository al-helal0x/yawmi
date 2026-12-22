// OWNER: Member 5. contracts/algorithms.md §3 — must match the web version (M3).
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/phase4.dart' show kMinGapMin;
import 'habit.dart';
import 'habit_strings.dart';
import 'pace.dart';
import 'pages_strings.dart';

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

String _whatOf(Goal g) {
  final art = _domainWithArticle[g.domain] ?? '';
  return art.isNotEmpty ? 'هدف $art' : 'هدف «${g.title}»';
}

String _reasonAr(Goal g, int remaining) => 'متبقي لك $remaining دقيقة من ${_whatOf(g)} هذا الأسبوع';

class _Scored {
  _Scored(this.goal, this.remaining, this.score, this.lastActivity, this.habit, this.pagesOnly, this.paceTenths);
  final Goal goal;
  /// Minutes left (pages left when [pagesOnly]).
  final int remaining;
  final double score;
  final DateTime? lastActivity; // null = never => treated as oldest
  final int habit; // habit_count (0 when [now] is not given)
  final bool pagesOnly; // goal counted only in pages (no minutes target to use)
  final int? paceTenths; // reading pace of a pages/both goal, null = unknown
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
    if (!g.active || g.deletedAt != null) continue;
    // A goal counted in pages without a usable minutes target is measured in pages; every other goal exactly as before.
    final pagesOnly = goalUsesPages(g) && g.weeklyTargetPages > 0 && (!goalUsesMinutes(g) || g.weeklyTargetMin <= 0);
    if (!pagesOnly && (!goalUsesMinutes(g) || g.weeklyTargetMin <= 0)) continue;
    final mine = done.where((a) => a.goalId == g.id).toList();
    final doneMin = mine.where(inWeek).fold<int>(0, (s, a) => s + a.durationMin);
    final donePages = pagesOnly ? mine.where(inWeek).fold<int>(0, (s, a) => s + (a.pages ?? 0)) : 0;
    final remaining = pagesOnly ? g.weeklyTargetPages - donePages : g.weeklyTargetMin - doneMin;
    if (remaining <= 0) continue;

    var score = remaining / (pagesOnly ? g.weeklyTargetPages : g.weeklyTargetMin);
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
    final tenths = goalUsesPages(g) ? paceTenthsOfGoal(activities, g.id, now ?? DateTime.now()) : null;
    scored.add(_Scored(g, remaining, score, last, habit, pagesOnly, tenths));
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
    final raw = s.pagesOnly
        ? (gapMin < _kMaxSuggestionMin ? gapMin : _kMaxSuggestionMin)
        : [s.remaining, gapMin, _kMaxSuggestionMin].reduce((a, b) => a < b ? a : b);
    var reason = s.pagesOnly ? PagesStrings.reasonPages(s.remaining, _whatOf(s.goal)) : _reasonAr(s.goal, s.remaining);
    if (s.habit >= 2) reason = HabitStrings.withHabit(reason);
    final t = s.paceTenths;
    if (t != null) {
      final pages = pagesForGap(gapMin, t);
      if (pages > 0) reason = PagesStrings.withApprox(reason, pages);
    }
    return Suggestion(
      goalId: s.goal.id,
      title: s.goal.title,
      domain: s.goal.domain,
      minutes: _roundTo5(raw),
      reason: reason,
    );
  }).toList();
}
