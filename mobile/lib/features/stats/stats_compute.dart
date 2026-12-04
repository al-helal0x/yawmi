// OWNER: Member 5. Pure dashboard maths (no Flutter imports) — contracts/dashboard_spec.md (★ widgets).
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../goals/goal_progress.dart' show isInWeek, weekEndOf;
import '../sleep/sleep_adherence.dart';
import 'stats_strings.dart';

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

int _roundHalfUp(double x) => (x + 0.5).floor();

/// Relative change in percent vs the previous value; null when the previous value is 0 (no baseline).
int? pctChange(num current, num previous) {
  if (previous == 0) return null;
  return _roundHalfUp((current - previous) / previous * 100);
}

// ---------------------------------------------------------------- engine inputs

/// One resolved day produced by the schedule engine (`resolveDay` + `computeGaps`); read-only for this module.
class DayEngine {
  const DayEngine({required this.date, required this.blocks, required this.gaps, required this.dayStart, required this.dayEnd});
  final DateTime date;
  final List<ResolvedBlock> blocks;
  final List<Gap> gaps;
  final DateTime dayStart;
  final DateTime dayEnd;
}

/// Minutes per block kind. Blocks are clipped to the day bounds and overlaps are counted once (the earlier
/// block wins); the free time is the sum of the engine's gaps.
Map<BlockKind, int> timeByKind(List<DayEngine> days) {
  final out = {for (final k in BlockKind.values) k: 0};
  for (final d in days) {
    final sorted = [...d.blocks]..sort((a, b) => a.start.compareTo(b.start));
    var cursor = d.dayStart;
    for (final b in sorted) {
      final s = [b.start, cursor, d.dayStart].reduce((a, c) => a.isAfter(c) ? a : c);
      final e = b.end.isAfter(d.dayEnd) ? d.dayEnd : b.end;
      if (e.isAfter(s)) {
        out[b.kind] = out[b.kind]! + e.difference(s).inMinutes;
        cursor = e;
      }
    }
    out[BlockKind.free] = out[BlockKind.free]! + d.gaps.fold<int>(0, (s, g) => s + g.minutes);
  }
  return out;
}

// ---------------------------------------------------------------- activities

bool _countsAsInvested(Activity a) => a.deletedAt == null && a.status == ActivityStatus.done;

int investedMinutes(List<Activity> activities, DateTime weekStart) => activities
    .where((a) => _countsAsInvested(a) && isInWeek(a.startedAt, weekStart))
    .fold<int>(0, (s, a) => s + a.durationMin);

class DailyBar {
  const DailyBar(this.date, this.byDomain);
  final DateTime date;
  final Map<GoalDomain, int> byDomain;
  int get total => byDomain.values.fold(0, (s, v) => s + v);
}

/// 7 days from [weekStart], minutes of done activities per goal domain.
List<DailyBar> dailyAchievement(List<Activity> activities, DateTime weekStart) {
  final bars = <DailyBar>[];
  for (var i = 0; i < 7; i++) {
    final day = addDays(weekStart, i);
    final m = <GoalDomain, int>{};
    for (final a in activities) {
      if (!_countsAsInvested(a)) continue;
      final l = a.startedAt.toLocal();
      if (l.year == day.year && l.month == day.month && l.day == day.day) {
        m[a.domain] = (m[a.domain] ?? 0) + a.durationMin;
      }
    }
    bars.add(DailyBar(day, m));
  }
  return bars;
}

// ---------------------------------------------------------------- goals

class GoalBar {
  const GoalBar({required this.goal, required this.doneMin, required this.expectedMin});
  final Goal goal;
  final int doneMin;
  /// "Expected so far": target × elapsed days / 7.
  final int expectedMin;
  int get target => goal.weeklyTargetMin;
  double get fraction => target <= 0 ? 0 : (doneMin / target).clamp(0.0, 1.0).toDouble();
  double get expectedFraction => target <= 0 ? 0 : (expectedMin / target).clamp(0.0, 1.0).toDouble();
  int get pct => target <= 0 ? 0 : _roundHalfUp(100 * doneMin / target);
}

/// Days of the week that have started by [today] (1..7). A past week is fully elapsed; a future week is 0.
int elapsedDays(DateTime weekStart, DateTime today) {
  final t = DateTime(today.year, today.month, today.day);
  final diff = t.difference(DateTime(weekStart.year, weekStart.month, weekStart.day)).inDays + 1;
  return diff.clamp(0, 7);
}

/// Active goals that have a weekly target, most behind first (by done/target, then by title).
List<GoalBar> goalBars(List<Goal> goals, List<Activity> activities, DateTime weekStart, DateTime today) {
  final elapsed = elapsedDays(weekStart, today);
  final out = <GoalBar>[];
  for (final g in goals) {
    if (g.deletedAt != null || !g.active || g.weeklyTargetMin <= 0) continue;
    final done = activities
        .where((a) => _countsAsInvested(a) && a.goalId == g.id && isInWeek(a.startedAt, weekStart))
        .fold<int>(0, (s, a) => s + a.durationMin);
    out.add(GoalBar(goal: g, doneMin: done, expectedMin: _roundHalfUp(g.weeklyTargetMin * elapsed / 7)));
  }
  out.sort((a, b) {
    final c = (a.doneMin / a.target).compareTo(b.doneMin / b.target);
    return c != 0 ? c : a.goal.title.compareTo(b.goal.title);
  });
  return out;
}

/// Σ done / Σ target over the active goals (percent), or null when there are no targets.
int? goalsAchievementPct(List<Goal> goals, List<Activity> activities, DateTime weekStart) {
  var target = 0, done = 0;
  for (final g in goals) {
    if (g.deletedAt != null || !g.active || g.weeklyTargetMin <= 0) continue;
    target += g.weeklyTargetMin;
    done += activities
        .where((a) => _countsAsInvested(a) && a.goalId == g.id && isInWeek(a.startedAt, weekStart))
        .fold<int>(0, (s, a) => s + a.durationMin);
  }
  return target == 0 ? null : _roundHalfUp(100 * done / target);
}

// ---------------------------------------------------------------- trips

int commuteMinutes(List<Trip> trips, DateTime weekStart) => trips
    .where((t) => t.deletedAt == null && t.durationMin != null && isInWeek(t.startedAt, weekStart))
    .fold<int>(0, (s, t) => s + t.durationMin!);

// ---------------------------------------------------------------- insights

enum InsightKind { sleepLate, sleepStreak, goalBehind, bestDay, idleFree, inbox, commute }

class Insight {
  const Insight({required this.kind, required this.priority, required this.text});
  final InsightKind kind;
  final int priority;
  final String text;
}

class InsightInput {
  const InsightInput({
    required this.hasBedtimeTarget,
    required this.window,
    required this.goals,
    required this.elapsedDays,
    required this.daily,
    required this.freeMin,
    required this.investedMin,
    required this.inboxIdeas,
    required this.commuteMin,
    required this.prevCommuteMin,
  });
  final bool hasBedtimeTarget;
  /// Sleep adherence over the DISPLAYED week's nights (the chart separately shows 14 nights).
  final Adherence window;
  final List<GoalBar> goals;
  final int elapsedDays;
  final List<DailyBar> daily;
  final int freeMin;
  final int investedMin;
  final int inboxIdeas;
  final int commuteMin;
  final int prevCommuteMin;
}

/// Rules 1..7 of dashboard_spec.md, evaluated in order; returns at most [limit] insights.
List<Insight> buildInsights(InsightInput i, {int limit = 4}) {
  final out = <Insight>[];

  // 1: bedtime missed often (needs >= 3 tracked nights and rate < 60%). Only late nights make "تأخرتَ" true.
  final w = i.window;
  if (i.hasBedtimeTarget && w.trackedNights >= 3 && (w.bedtimeRatePct ?? 100) < 60) {
    final missedNights = w.nights.where((n) => n.bedtimeMet == false).toList();
    final late = missedNights.where((n) => (n.bedtimeDevMin ?? 0) > 0).toList();
    if (late.isNotEmpty) {
      final avgLate = _roundHalfUp(late.fold<int>(0, (s, n) => s + n.bedtimeDevMin!) / late.length);
      out.add(Insight(kind: InsightKind.sleepLate, priority: 1, text: StatsStrings.insightLate(missedNights.length, w.trackedNights, avgLate)));
    }
  }
  // 2: streak >= 3
  if (i.hasBedtimeTarget && (w.bedtimeStreak ?? 0) >= 3) {
    out.add(Insight(kind: InsightKind.sleepStreak, priority: 2, text: StatsStrings.insightStreak(w.bedtimeStreak!)));
  }
  // 3: an active goal, >= 5 days elapsed, done < 40% (the most behind one)
  if (i.elapsedDays >= 5) {
    for (final g in i.goals) {
      if (g.target > 0 && g.doneMin / g.target < 0.40) {
        out.add(Insight(kind: InsightKind.goalBehind, priority: 3, text: StatsStrings.insightGoalBehind(g.goal.title, g.pct)));
        break; // goals are sorted most-behind first
      }
    }
  }
  // 4: best day
  DailyBar? best;
  for (final d in i.daily) {
    if (d.total > 0 && (best == null || d.total > best.total)) best = d;
  }
  if (best != null) {
    final name = StatsStrings.weekdays[best.date.weekday - 1];
    out.add(Insight(kind: InsightKind.bestDay, priority: 4, text: StatsStrings.insightBestDay(name, best.total)));
  }
  // 5: idle free time
  if (i.freeMin - i.investedMin >= 300) {
    out.add(Insight(kind: InsightKind.idleFree, priority: 5, text: StatsStrings.insightFree(_roundHalfUp((i.freeMin - i.investedMin) / 60))));
  }
  // 6: inbox
  if (i.inboxIdeas >= 10) {
    out.add(Insight(kind: InsightKind.inbox, priority: 6, text: StatsStrings.insightInbox(i.inboxIdeas)));
  }
  // 7: commute up >= 20%
  final change = pctChange(i.commuteMin, i.prevCommuteMin);
  if (change != null && change >= 20) {
    out.add(Insight(kind: InsightKind.commute, priority: 7, text: StatsStrings.insightCommute(change)));
  }

  out.sort((a, b) => a.priority.compareTo(b.priority));
  return out.take(limit).toList();
}

// ---------------------------------------------------------------- whole dashboard

class Kpi {
  const Kpi({this.value, this.changePct, this.inPoints = false});
  final int? value; // minutes for time KPIs, percent for rate KPIs; null = no data
  /// vs previous week; null = no baseline. Relative % for time KPIs, PERCENTAGE POINTS for rate KPIs (inPoints).
  final int? changePct;
  final bool inPoints;
}

/// Change of a rate (already a percent) in percentage points; null when either side has no data.
int? pointsChange(int? current, int? previous) => (current == null || previous == null) ? null : current - previous;

class StatsData {
  const StatsData({
    required this.weekStart,
    required this.investedKpi,
    required this.sleepKpi,
    required this.goalsKpi,
    required this.commuteKpi,
    required this.timeByKind,
    required this.daily,
    required this.goals,
    required this.sleepWindow,
    required this.hasBedtimeTarget,
    required this.targetBedtime,
    required this.bedtimeTolerance,
    required this.insights,
    required this.hasAnyData,
  });
  final DateTime weekStart;
  final Kpi investedKpi, sleepKpi, goalsKpi, commuteKpi;
  final Map<BlockKind, int> timeByKind;
  final List<DailyBar> daily;
  final List<GoalBar> goals;
  final Adherence sleepWindow;
  final bool hasBedtimeTarget;
  final String? targetBedtime;
  final int bedtimeTolerance;
  final List<Insight> insights;
  final bool hasAnyData;
  int get totalTimeMin => timeByKind.values.fold(0, (s, v) => s + v);
}

/// Everything the page shows, from plain lists (so it can be unit-tested without Flutter).
/// [days] = the 7 engine-resolved days of the selected week; [prevDays] = the previous week's (only needed for the
/// commute fallback below).
StatsData buildStats({
  required UserSettings settings,
  required List<Goal> goals,
  required List<Activity> activities,
  required List<SleepLog> sleepLogs,
  required List<Trip> trips,
  required List<Idea> ideas,
  required List<DayEngine> days,
  List<DayEngine> prevDays = const [],
  required DateTime weekStart,
  required DateTime today,
}) {
  final prevStart = addDays(weekStart, -7);
  final weekEnd = weekEndOf(weekStart);

  final invested = investedMinutes(activities, weekStart);
  final prevInvested = investedMinutes(activities, prevStart);

  final adh = sleepAdherence(settings, sleepLogs);
  final hasBed = settings.targetBedtime != null;
  final hasWake = settings.targetWakeTime != null;
  Adherence range(DateTime from, DateTime toExclusive) =>
      adherenceInRange(adh, _iso(from), _iso(addDays(toExclusive, -1)), hasBedtime: hasBed, hasWake: hasWake);
  final weekAdh = range(weekStart, weekEnd);
  final prevAdh = range(prevStart, weekStart);
  int? rateOf(Adherence a) => (hasBed && a.trackedNights > 0) ? a.bedtimeRatePct : null;
  final sleepNow = rateOf(weekAdh);
  final sleepPrev = rateOf(prevAdh);
  // The chart shows the last 14 nights; the insights use the DISPLAYED week only (weekAdh).
  final window = range(addDays(weekEnd, -14), weekEnd);

  final goalsNow = goalsAchievementPct(goals, activities, weekStart);
  final goalsPrev = goalsAchievementPct(goals, activities, prevStart);

  // Commute hours: from `trips`; when the displayed week has no trips, from the schedule's commute blocks
  // (both weeks use the same source so the comparison is like-for-like).
  final tripsNow = commuteMinutes(trips, weekStart);
  final byKind = timeByKind(days);
  final commute = tripsNow > 0 ? tripsNow : byKind[BlockKind.commute]!;
  final prevCommute = tripsNow > 0 ? commuteMinutes(trips, prevStart) : timeByKind(prevDays)[BlockKind.commute]!;

  final daily = dailyAchievement(activities, weekStart);
  final bars = goalBars(goals, activities, weekStart, today);
  final freeMin = days.fold<int>(0, (s, d) => s + d.gaps.fold<int>(0, (a, g) => a + g.minutes));
  final inbox = ideas.where((i) => i.deletedAt == null && i.status == IdeaStatus.inbox).length;

  final insights = buildInsights(InsightInput(
    hasBedtimeTarget: hasBed,
    window: weekAdh,
    goals: bars,
    elapsedDays: elapsedDays(weekStart, today),
    daily: daily,
    freeMin: freeMin,
    investedMin: invested,
    inboxIdeas: inbox,
    commuteMin: commute,
    prevCommuteMin: prevCommute,
  ));

  return StatsData(
    weekStart: weekStart,
    investedKpi: Kpi(value: invested, changePct: pctChange(invested, prevInvested)),
    sleepKpi: Kpi(value: sleepNow, changePct: pointsChange(sleepNow, sleepPrev), inPoints: true),
    goalsKpi: Kpi(value: goalsNow, changePct: pointsChange(goalsNow, goalsPrev), inPoints: true),
    commuteKpi: Kpi(value: commute, changePct: pctChange(commute, prevCommute)),
    timeByKind: byKind,
    daily: daily,
    goals: bars,
    sleepWindow: window,
    hasBedtimeTarget: hasBed,
    targetBedtime: settings.targetBedtime,
    bedtimeTolerance: settings.bedtimeToleranceMin,
    insights: insights,
    hasAnyData: invested > 0 || window.trackedNights > 0 || bars.isNotEmpty || commute > 0 || byKind.values.any((v) => v > 0),
  );
}
