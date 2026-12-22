// OWNER: Member 5. Pure dashboard maths (no Flutter imports) — contracts/dashboard_spec.md (★ widgets).
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/phase4.dart' show kMinGapMin;
import '../goals/goal_progress.dart' show isInWeek, weekEndOf;
import '../goals/pace.dart' show goalUsesMinutes, goalUsesPages;
import '../sleep/sleep_adherence.dart';
import 'stats_prayer_strings.dart';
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

/// One resolved day produced by the schedule engine (`resolveDay` + `dayBounds`); read-only for this module.
class DayEngine {
  const DayEngine({required this.date, required this.blocks, required this.dayStart, required this.dayEnd, this.routineMargins = const {}});
  final DateTime date;
  final List<ResolvedBlock> blocks;
  /// The day window: wake target .. bedtime target of that day (anchored or fixed — the engine decides).
  final DateTime dayStart;
  final DateTime dayEnd;
  /// routine id -> `margin_min` override (routines without an override use the settings' `trip_margin_min`).
  final Map<String, int> routineMargins;
}

// ---------------------------------------------------------------- the time ledger (rule A)

class LedgerBlock {
  const LedgerBlock({required this.kind, required this.start, required this.end, this.marginMin});
  final BlockKind kind;
  final DateTime start;
  final DateTime end;
  /// Per-routine margin override (commute blocks only); null = use the settings' margin.
  final int? marginMin;
}

/// Every minute of the window belongs to exactly one account (rule A):
/// accounts = block kinds + `margin`; the balancing account is free time (gaps >= 15 min); gaps < 15 min are crumbs.
/// Invariant: sum(kinds) + margin + free + crumbs == windowMin.
class DayLedger {
  const DayLedger({required this.kinds, required this.margin, required this.free, required this.crumbs, required this.windowMin, required this.gaps});
  final Map<BlockKind, int> kinds;
  final int margin;
  final int free;
  final int crumbs;
  final int windowMin;
  final List<Gap> gaps;
  int get accountsMin => kinds.values.fold(0, (s, v) => s + v) + margin;
  bool get balanced => accountsMin + free + crumbs == windowMin;
}

/// Reference: tools/phase3_reference.py `ledger()`. Earliest start wins an overlap (ties keep input order);
/// margins (commute blocks only, `m` minutes before the start and after the end) yield to every block and are clipped
/// by the window; they are computed, never stored.
DayLedger computeDayLedger({
  required List<LedgerBlock> blocks,
  required DateTime winStart,
  required DateTime winEnd,
  required int tripMargin,
  required int safetyPct,
}) {
  final len = winEnd.difference(winStart).inMinutes;
  if (len <= 0) return const DayLedger(kinds: {}, margin: 0, free: 0, crumbs: 0, windowMin: 0, gaps: []);
  const none = -1, marginCode = -2;
  final owner = List<int>.filled(len, none);
  int off(DateTime t) => t.difference(winStart).inMinutes;

  final order = List<int>.generate(blocks.length, (i) => i)
    ..sort((a, b) {
      final c = blocks[a].start.compareTo(blocks[b].start);
      return c != 0 ? c : a.compareTo(b); // stable: List.sort is not
    });
  for (final i in order) {
    final b = blocks[i];
    final lo = off(b.start) < 0 ? 0 : off(b.start);
    final hi = off(b.end) > len ? len : off(b.end);
    for (var m = lo; m < hi; m++) {
      if (owner[m] == none) owner[m] = b.kind.index;
    }
  }
  for (final b in blocks) {
    if (b.kind != BlockKind.commute) continue;
    final mg = b.marginMin ?? tripMargin;
    final st = off(b.start), en = off(b.end);
    for (final (lo, hi) in [(st - mg, st), (en, en + mg)]) {
      final from = lo < 0 ? 0 : lo;
      final to = hi > len ? len : hi;
      for (var m = from; m < to; m++) {
        if (owner[m] == none) owner[m] = marginCode;
      }
    }
  }

  final kinds = <BlockKind, int>{};
  var margin = 0, crumbs = 0, free = 0;
  final gaps = <Gap>[];
  var i = 0;
  while (i < len) {
    if (owner[i] == none) {
      var j = i;
      while (j < len && owner[j] == none) {
        j++;
      }
      final n = j - i;
      if (n >= kMinGapMin) {
        gaps.add(Gap(
          start: winStart.add(Duration(minutes: i)),
          end: winStart.add(Duration(minutes: j)),
          minutes: n,
          usableMinutes: n * (100 - safetyPct) ~/ 100,
        ));
        free += n;
      } else {
        crumbs += n;
      }
      i = j;
    } else {
      if (owner[i] == marginCode) {
        margin++;
      } else {
        final k = BlockKind.values[owner[i]];
        kinds[k] = (kinds[k] ?? 0) + 1;
      }
      i++;
    }
  }
  return DayLedger(kinds: kinds, margin: margin, free: free, crumbs: crumbs, windowMin: len, gaps: gaps);
}

/// The ledger of one engine day (blocks of the engine + the settings' margins).
DayLedger dayLedger(DayEngine d, {required int tripMargin, required int safetyPct}) => computeDayLedger(
      blocks: [for (final b in d.blocks) LedgerBlock(kind: b.kind, start: b.start, end: b.end, marginMin: b.routineId == null ? null : d.routineMargins[b.routineId])],
      winStart: d.dayStart,
      winEnd: d.dayEnd,
      tripMargin: tripMargin,
      safetyPct: safetyPct,
    );

/// Sum of the daily ledgers of a week (the invariant holds for the sum too).
class LedgerTotals {
  const LedgerTotals({required this.kinds, required this.margin, required this.free, required this.crumbs, required this.windowMin});
  final Map<BlockKind, int> kinds;
  final int margin;
  final int free;
  final int crumbs;
  final int windowMin;
  int get accountsMin => kinds.values.fold(0, (s, v) => s + v) + margin;
  bool get balanced => accountsMin + free + crumbs == windowMin;
  int kind(BlockKind k) => kinds[k] ?? 0;
  static const empty = LedgerTotals(kinds: {}, margin: 0, free: 0, crumbs: 0, windowMin: 0);
}

/// Which part of the ledger a legend entry stands for (the page picks the colour from it).
enum LedgerPart { kind, margin, free, crumbs }

class LedgerEntry {
  const LedgerEntry({required this.part, required this.kind, required this.label, required this.min, required this.hours});
  final LedgerPart part;
  /// Set only when [part] is [LedgerPart.kind].
  final BlockKind? kind;
  final String label;
  final int min;
  /// Text such as "2.8 س".
  final String hours;
}

/// Display label of a ledger account. `prayer` shows as "الصلاة وما يتصل بها"; every other kind keeps its own label.
String statsAccountLabel(BlockKind k) => k == BlockKind.prayer ? StatsPrayerStrings.prayerAccountLabel : k.labelAr;

/// Hours with one decimal from whole minutes, rounded half UP with integers only: tenths = floor((2S+n)/(2n)), S = 10*min, n = 60.
String prayerHoursText(int minutes) {
  final tenths = (20 * minutes + 60) ~/ 120;
  final whole = tenths ~/ 10;
  final frac = tenths % 10;
  return frac == 0 ? '$whole ${StatsStrings.hoursUnit}' : '$whole.$frac ${StatsStrings.hoursUnit}';
}

/// Legend entries of the time-distribution card, in display order: kinds, margin, free, crumbs. Zero accounts are left out
/// (a missing or empty prayer account produces no entry and no message). Old entries keep their old hours text.
List<LedgerEntry> ledgerEntries(LedgerTotals l) {
  final out = <LedgerEntry>[];
  for (final k in BlockKind.values) {
    if (k == BlockKind.free || l.kind(k) <= 0) continue;
    final m = l.kind(k);
    out.add(LedgerEntry(
        part: LedgerPart.kind,
        kind: k,
        label: statsAccountLabel(k),
        min: m,
        hours: k == BlockKind.prayer ? prayerHoursText(m) : StatsStrings.hoursOf(m / 60)));
  }
  if (l.margin > 0) {
    out.add(LedgerEntry(part: LedgerPart.margin, kind: null, label: StatsStrings.marginLabel, min: l.margin, hours: StatsStrings.hoursOf(l.margin / 60)));
  }
  final freeAll = l.free + l.kind(BlockKind.free);
  if (freeAll > 0) {
    out.add(LedgerEntry(part: LedgerPart.free, kind: null, label: StatsStrings.freeLabel, min: freeAll, hours: StatsStrings.hoursOf(freeAll / 60)));
  }
  if (l.crumbs > 0) {
    out.add(LedgerEntry(part: LedgerPart.crumbs, kind: null, label: StatsStrings.crumbsLabel, min: l.crumbs, hours: StatsStrings.hoursOf(l.crumbs / 60)));
  }
  return out;
}

LedgerTotals weekLedger(List<DayEngine> days, {required int tripMargin, required int safetyPct}) {
  final kinds = <BlockKind, int>{};
  var margin = 0, free = 0, crumbs = 0, window = 0;
  for (final d in days) {
    final l = dayLedger(d, tripMargin: tripMargin, safetyPct: safetyPct);
    l.kinds.forEach((k, v) => kinds[k] = (kinds[k] ?? 0) + v);
    margin += l.margin;
    free += l.free;
    crumbs += l.crumbs;
    window += l.windowMin;
  }
  return LedgerTotals(kinds: kinds, margin: margin, free: free, crumbs: crumbs, windowMin: window);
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
  const GoalBar({required this.goal, required this.doneMin, required this.expectedMin, this.donePages = 0, this.expectedPages = 0});
  final Goal goal;
  final int doneMin;
  /// \"Expected so far\": target × elapsed days / 7.
  final int expectedMin;
  /// Pages done this week and the pages \"expected so far\" (0 for a goal counted only in minutes).
  final int donePages;
  final int expectedPages;

  /// Minutes target (0 for a goal counted only in pages).
  int get target => goalUsesMinutes(goal) ? goal.weeklyTargetMin : 0;

  /// Pages target (0 for a goal counted only in minutes).
  int get targetPages => goalUsesPages(goal) ? goal.weeklyTargetPages : 0;
  bool get hasPages => targetPages > 0;

  double get _pagesFraction => targetPages <= 0 ? 0 : (donePages / targetPages).clamp(0.0, 1.0).toDouble();
  double get _expectedPagesFraction => targetPages <= 0 ? 0 : (expectedPages / targetPages).clamp(0.0, 1.0).toDouble();

  /// The minutes fraction (exactly the old value for a minutes goal); the pages fraction for a goal without a minutes target.
  double get fraction => target <= 0 ? _pagesFraction : (doneMin / target).clamp(0.0, 1.0).toDouble();
  double get expectedFraction => target <= 0 ? _expectedPagesFraction : (expectedMin / target).clamp(0.0, 1.0).toDouble();
  int get pct => target <= 0 ? (targetPages <= 0 ? 0 : (200 * donePages + targetPages) ~/ (2 * targetPages)) : _roundHalfUp(100 * doneMin / target);

  /// Sort key "how far along": the same expression as before for goals with a minutes target.
  double get _ratio => target > 0 ? doneMin / target : (targetPages > 0 ? donePages / targetPages : 0.0);
}

/// Days of the week that have started by [today] (1..7). A past week is fully elapsed; a future week is 0.
int elapsedDays(DateTime weekStart, DateTime today) {
  final t = DateTime(today.year, today.month, today.day);
  final diff = t.difference(DateTime(weekStart.year, weekStart.month, weekStart.day)).inDays + 1;
  return diff.clamp(0, 7);
}

/// Active goals that have a weekly target, most behind first (by done/target, then by title).
/// A goal counted in pages also has its pages of the week; a goal with only a pages target is listed too.
List<GoalBar> goalBars(List<Goal> goals, List<Activity> activities, DateTime weekStart, DateTime today) {
  final elapsed = elapsedDays(weekStart, today);
  final out = <GoalBar>[];
  for (final g in goals) {
    if (g.deletedAt != null || !g.active) continue;
    final minutesTarget = goalUsesMinutes(g) ? g.weeklyTargetMin : 0;
    final pagesTarget = goalUsesPages(g) ? g.weeklyTargetPages : 0;
    if (minutesTarget <= 0 && pagesTarget <= 0) continue;
    final mine = activities.where((a) => _countsAsInvested(a) && a.goalId == g.id && isInWeek(a.startedAt, weekStart));
    final done = mine.fold<int>(0, (s, a) => s + a.durationMin);
    final donePages = pagesTarget > 0 ? mine.fold<int>(0, (s, a) => s + (a.pages ?? 0)) : 0;
    out.add(GoalBar(
      goal: g,
      doneMin: done,
      expectedMin: _roundHalfUp(minutesTarget * elapsed / 7),
      donePages: donePages,
      expectedPages: (2 * pagesTarget * elapsed + 7) ~/ 14, // half up, integers only: floor((2S+n)/(2n)), n = 7
    ));
  }
  out.sort((a, b) {
    final c = a._ratio.compareTo(b._ratio);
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
    required this.ledger,
    required this.daily,
    required this.goals,
    required this.sleepWindow,
    required this.hasBedtimeTarget,
    required this.targetBedtime,
    required this.bedtimeAnchored,
    required this.bedtimeTolerance,
    required this.insights,
    required this.hasAnyData,
  });
  final DateTime weekStart;
  final Kpi investedKpi, sleepKpi, goalsKpi, commuteKpi;
  final LedgerTotals ledger;
  final List<DailyBar> daily;
  final List<GoalBar> goals;
  final Adherence sleepWindow;
  final bool hasBedtimeTarget;
  /// Fixed bedtime clock for the chart axis; null when the bedtime is prayer-anchored (axis in minutes).
  final String? targetBedtime;
  final bool bedtimeAnchored;
  final int bedtimeTolerance;
  final List<Insight> insights;
  final bool hasAnyData;
  int get totalTimeMin => ledger.windowMin;
}

/// Everything the page shows, from plain lists (so it can be unit-tested without Flutter).
/// [days] = the 7 engine-resolved days of the selected week; [prevDays] = the previous week's (only needed for the
/// commute fallback below). [prayer] supplies the prayer times of the nights when a sleep target is anchored (rule S).
StatsData buildStats({
  required UserSettings settings,
  required List<Goal> goals,
  required List<Activity> activities,
  required List<SleepLog> sleepLogs,
  required List<Trip> trips,
  required List<Idea> ideas,
  required List<DayEngine> days,
  List<DayEngine> prevDays = const [],
  PrayerTimeLookup? prayer,
  required DateTime weekStart,
  required DateTime today,
}) {
  final prevStart = addDays(weekStart, -7);
  final weekEnd = weekEndOf(weekStart);

  final invested = investedMinutes(activities, weekStart);
  final prevInvested = investedMinutes(activities, prevStart);

  final adh = sleepAdherence(settings, sleepLogs, prayer: prayer);
  final hasBed = hasBedtimeTarget(settings);
  final hasWake = hasWakeTarget(settings);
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
  final ledger = weekLedger(days, tripMargin: settings.tripMarginMin, safetyPct: settings.safetyMarginPct);
  final commute = tripsNow > 0 ? tripsNow : ledger.kind(BlockKind.commute);
  final prevCommute = tripsNow > 0
      ? commuteMinutes(trips, prevStart)
      : weekLedger(prevDays, tripMargin: settings.tripMarginMin, safetyPct: settings.safetyMarginPct).kind(BlockKind.commute);

  final daily = dailyAchievement(activities, weekStart);
  final bars = goalBars(goals, activities, weekStart, today);
  final freeMin = ledger.free; // free time = the balancing account of the ledger (gaps >= 15 min, margins excluded)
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
    ledger: ledger,
    daily: daily,
    goals: bars,
    sleepWindow: window,
    hasBedtimeTarget: hasBed,
    targetBedtime: settings.bedtimePrayer != null ? null : settings.targetBedtime,
    bedtimeAnchored: settings.bedtimePrayer != null,
    bedtimeTolerance: settings.bedtimeToleranceMin,
    insights: insights,
    hasAnyData: invested > 0 || window.trackedNights > 0 || bars.isNotEmpty || commute > 0 || ledger.windowMin > 0,
  );
}
