// OWNER: Member 5 (round M). Pure year, review and week stats (contracts/routine_insights.md §3-§5);
// test_vectors/round_m.json judges. Integers only; dates are walked in UTC.
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import 'habit_logic.dart';

class HabitYear {
  const HabitYear({this.months = const [], this.best, this.span});
  final List<int?> months;
  final int? best;
  final List<int>? span;
}

class ReviewRow {
  const ReviewRow({required this.id, required this.done, required this.expected, required this.pct, this.lowerTo});
  final String id;
  final int done;
  final int expected;
  final int pct;

  /// Only for the weak habit.
  final int? lowerTo;
}

class WeekReview {
  const WeekReview(
      {required this.from, required this.to, this.done = 0, this.expected = 0, this.pct, this.good = const [], this.weak});
  final String from;
  final String to;
  final int done;
  final int expected;
  final int? pct;
  final List<ReviewRow> good;
  final ReviewRow? weak;
}

/// [localDate] is the device-local date of `started_at`.
class StatActivity {
  const StatActivity(
      {required this.localDate, required this.durationMin, required this.domain, this.goalId, required this.status, this.deleted = false});
  final String localDate;
  final int durationMin;
  final String domain;
  final String? goalId;
  final String status;
  final bool deleted;
}

class StatGroup {
  const StatGroup({required this.key, required this.minutes});
  final String key;
  final int minutes;
}

class TopDay {
  const TopDay({required this.date, required this.minutes, required this.group});
  final String date;
  final int minutes;
  final StatGroup group;
}

class WeekStats {
  const WeekStats(
      {required this.from, this.total = 0, this.previous = 0, this.days = const [], this.groups = const [], this.topDay});
  final String from;
  final int total;
  final int previous;
  final List<int> days;
  final List<StatGroup> groups;
  final TopDay? topDay;
}

DateTime _date(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

DateTime _addDays(DateTime d, int n) => DateTime.utc(d.year, d.month, d.day + n);

DateTime _weekStart(DateTime d, int weekStartIso) => _addDays(d, -((d.weekday - weekStartIso) % 7));

HabitYear habitsYear(List<Habit> habits, List<HabitLog> logs, int year, String todayIso, int weekStartIso) {
  final months = <int?>[];
  int? best;
  var bestPct = -1;
  int? first;
  int? last;
  for (var m = 1; m <= 12; m++) {
    final from = toIsoDate(DateTime.utc(year, m, 1));
    final to = toIsoDate(DateTime.utc(year, m + 1, 0));
    final pct = habitsPeriod(habits, logs, from, to, todayIso, weekStartIso).pct;
    months.add(pct);
    if (pct == null) continue;
    first ??= m;
    last = m;
    // Equal percentages: the later month wins.
    if (pct >= bestPct) {
      best = m;
      bestPct = pct;
    }
  }
  return HabitYear(
    months: months,
    best: best,
    span: first != null && last != null && first != last ? [first, last] : null,
  );
}

/// The times per week the habit asks for now.
int _weeklySize(Habit h) {
  if (h.freq == 'weekly') return h.weeklyCount;
  if (h.freq == 'daily') return 7;
  var days = 0;
  for (var i = 0; i < 7; i++) {
    if (h.daysMask & (1 << i) != 0) days++;
  }
  return days;
}

WeekReview weekReview(List<Habit> habits, List<HabitLog> logs, String todayIso, int weekStartIso) {
  final today = _date(todayIso);
  var start = _weekStart(today, weekStartIso);
  // The current week only on its last day, otherwise the previous one.
  if (today != _addDays(start, 6)) start = _addDays(start, -7);
  final from = toIsoDate(start);
  final to = toIsoDate(_addDays(start, 6));
  final total = habitsPeriod(habits, logs, from, to, todayIso, weekStartIso);

  final rows = <({Habit habit, int done, int expected, int pct})>[];
  for (final h in habits) {
    final t = habitPeriod(h, logs, from, to, todayIso, weekStartIso);
    final pct = t.pct;
    if (pct != null) rows.add((habit: h, done: t.done, expected: t.expected, pct: pct));
  }

  int byOrder(Habit a, Habit b) {
    final order = a.sortOrder.compareTo(b.sortOrder);
    return order != 0 ? order : a.id.compareTo(b.id);
  }

  final high = rows.where((r) => r.pct >= 80).toList()
    ..sort((a, b) {
      var c = b.pct.compareTo(a.pct);
      if (c == 0) c = b.done.compareTo(a.done);
      if (c == 0) c = byOrder(a.habit, b.habit);
      return c;
    });
  final low = rows.where((r) => r.pct < 60).toList()
    ..sort((a, b) {
      final c = a.pct.compareTo(b.pct);
      return c != 0 ? c : byOrder(a.habit, b.habit);
    });

  ReviewRow? weak;
  if (low.isNotEmpty) {
    final r = low.first;
    final n = r.done > 1 ? r.done - 1 : 1;
    weak = ReviewRow(
      id: r.habit.id,
      done: r.done,
      expected: r.expected,
      pct: r.pct,
      lowerTo: n < _weeklySize(r.habit) ? n : null,
    );
  }

  return WeekReview(
    from: from,
    to: to,
    done: total.done,
    expected: total.expected,
    pct: total.pct,
    good: [for (final r in high.take(2)) ReviewRow(id: r.habit.id, done: r.done, expected: r.expected, pct: r.pct)],
    weak: weak,
  );
}

/// The goal of the activity if it has one, otherwise its domain.
String _groupKey(StatActivity a) {
  final goal = a.goalId;
  return goal != null && goal.isNotEmpty ? 'goal:$goal' : 'domain:${a.domain}';
}

/// Minutes per group, largest first, then by key.
List<StatGroup> _groups(List<StatActivity> rows) {
  final minutes = <String, int>{};
  for (final a in rows) {
    final key = _groupKey(a);
    minutes[key] = (minutes[key] ?? 0) + a.durationMin;
  }
  final out = [
    for (final e in minutes.entries)
      if (e.value > 0) StatGroup(key: e.key, minutes: e.value),
  ];
  out.sort((a, b) {
    final c = b.minutes.compareTo(a.minutes);
    return c != 0 ? c : a.key.compareTo(b.key);
  });
  return out;
}

int _sum(List<StatActivity> rows) => rows.fold(0, (total, a) => total + a.durationMin);

WeekStats weekStats(List<StatActivity> activities, String dateIso, int weekStartIso) {
  final start = _weekStart(_date(dateIso), weekStartIso);

  List<StatActivity> week(DateTime first) {
    final low = toIsoDate(first);
    final high = toIsoDate(_addDays(first, 6));
    return [
      for (final a in activities)
        if (!a.deleted && a.status == 'done' && a.localDate.compareTo(low) >= 0 && a.localDate.compareTo(high) <= 0) a,
    ];
  }

  final rows = week(start);
  final dates = [for (var i = 0; i < 7; i++) toIsoDate(_addDays(start, i))];
  final days = [for (final d in dates) _sum(rows.where((a) => a.localDate == d).toList())];

  // Equal minutes: the earlier day wins.
  var top = 0;
  for (var i = 1; i < 7; i++) {
    if (days[i] > days[top]) top = i;
  }
  TopDay? topDay;
  if (days[top] > 0) {
    final onTop = rows.where((a) => a.localDate == dates[top]).toList();
    topDay = TopDay(date: dates[top], minutes: days[top], group: _groups(onTop).first);
  }

  return WeekStats(
    from: dates.first,
    total: _sum(rows),
    previous: _sum(week(_addDays(start, -7))),
    days: days,
    groups: _groups(rows),
    topDay: topDay,
  );
}
