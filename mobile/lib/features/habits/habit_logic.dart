// OWNER: Member 5 (round L). Pure habit math (contracts/habits.md §3, §5); test_vectors/habits.json judges.
// Integers only. Dates are walked in UTC so a daylight-saving change never skips or repeats a day.
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';

class Tally {
  const Tally({this.done = 0, this.expected = 0, this.pct});
  final int done;
  final int expected;
  final int? pct;
}

class HabitDayItem {
  const HabitDayItem({required this.id, required this.done});
  final String id;
  final bool done;
}

class HabitDay {
  const HabitDay({this.items = const [], this.done = 0, this.total = 0, this.pct});
  final List<HabitDayItem> items;
  final int done;
  final int total;
  final int? pct;
}

class TopHabit {
  const TopHabit({required this.id, required this.pct});
  final String id;
  final int pct;
}

class HabitsTally {
  const HabitsTally({this.done = 0, this.expected = 0, this.pct, this.top = const []});
  final int done;
  final int expected;
  final int? pct;
  final List<TopHabit> top;
}

DateTime _date(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

DateTime _addDays(DateTime d, int n) => DateTime.utc(d.year, d.month, d.day + n);

DateTime _weekStart(DateTime d, int weekStartIso) => _addDays(d, -((d.weekday - weekStartIso) % 7));

int? _pct(int done, int expected) => expected == 0 ? null : (200 * done + expected) ~/ (2 * expected);

bool _live(Habit h) => h.active && h.deletedAt == null;

/// Several live rows for one (habit, day): the latest updated_at wins, then the larger id.
bool supersedes(HabitLog a, HabitLog b) {
  final newer = a.updatedAt.compareTo(b.updatedAt);
  return newer > 0 || (newer == 0 && a.id.compareTo(b.id) > 0);
}

/// Dates (yyyy-MM-dd) on which the habit reached its target, from start_date on.
Set<String> _doneDays(Habit habit, List<HabitLog> logs) {
  final best = <String, HabitLog>{};
  for (final log in logs) {
    if (log.habitId != habit.id || log.deletedAt != null) continue;
    final current = best[log.date];
    if (current == null || supersedes(log, current)) best[log.date] = log;
  }
  return {
    for (final log in best.values)
      if (log.value >= habit.target && log.date.compareTo(habit.startDate) >= 0) log.date,
  };
}

bool _isDue(Habit h, Set<String> done, DateTime d, int weekStartIso) {
  if (!_live(h) || d.isBefore(_date(h.startDate))) return false;
  if (h.freq == 'daily') return true;
  if (h.freq == 'days') return h.daysMask & (1 << (d.weekday - 1)) != 0;
  if (done.contains(toIsoDate(d))) return true;
  var before = 0;
  for (var x = _weekStart(d, weekStartIso); x.isBefore(d); x = _addDays(x, 1)) {
    if (done.contains(toIsoDate(x))) before++;
  }
  return before < h.weeklyCount;
}

HabitDay habitDayProgress(List<Habit> habits, List<HabitLog> logs, String dateIso, int weekStartIso) {
  final date = _date(dateIso);
  final sorted = [...habits]..sort((a, b) {
      final order = a.sortOrder.compareTo(b.sortOrder);
      return order != 0 ? order : a.id.compareTo(b.id);
    });
  final items = <HabitDayItem>[];
  var count = 0;
  for (final h in sorted) {
    final done = _doneDays(h, logs);
    if (!_isDue(h, done, date, weekStartIso)) continue;
    final isDone = done.contains(dateIso);
    if (isDone) count++;
    items.add(HabitDayItem(id: h.id, done: isDone));
  }
  return HabitDay(items: items, done: count, total: items.length, pct: _pct(count, items.length));
}

Tally habitPeriod(Habit habit, List<HabitLog> logs, String fromIso, String toIso, String todayIso, int weekStartIso) {
  if (!_live(habit)) return const Tally();
  final today = _date(todayIso);
  var from = _date(fromIso);
  final start = _date(habit.startDate);
  if (start.isAfter(from)) from = start;
  var to = _date(toIso);
  if (to.isAfter(today)) to = today;
  if (from.isAfter(to)) return const Tally();

  final done = _doneDays(habit, logs);
  var got = 0;
  var expected = 0;

  if (habit.freq != 'weekly') {
    for (var d = from; !d.isAfter(to); d = _addDays(d, 1)) {
      final isDone = done.contains(toIsoDate(d));
      // Today counts only once it is done.
      if (!_isDue(habit, done, d, weekStartIso) || (d == today && !isDone)) continue;
      expected++;
      if (isDone) got++;
    }
  } else {
    final n = habit.weeklyCount;
    for (var week = _weekStart(from, weekStartIso); !week.isAfter(to); week = _addDays(week, 7)) {
      final last = _addDays(week, 6);
      final low = week.isAfter(from) ? week : from;
      final high = last.isBefore(to) ? last : to;
      var count = 0;
      for (var d = low; !d.isAfter(high); d = _addDays(d, 1)) {
        if (done.contains(toIsoDate(d))) count++;
      }
      int weekDone;
      int weekExpected;
      if (!today.isBefore(week) && !today.isAfter(last)) {
        // Current week: the share covers the days before today, and is never below what is done.
        weekDone = count < n ? count : n;
        // Days before today, but only those inside the period.
        final inPeriod = high.difference(low).inDays + 1;
        final before = today.difference(low).inDays;
        final elapsed = before < inPeriod ? before : inPeriod;
        final share = (2 * n * elapsed + 7) ~/ 14;
        weekExpected = share > weekDone ? share : weekDone;
      } else {
        final days = high.difference(low).inDays + 1;
        weekExpected = (2 * n * days + 7) ~/ 14;
        weekDone = count < weekExpected ? count : weekExpected;
      }
      got += weekDone;
      expected += weekExpected;
    }
  }
  return Tally(done: got, expected: expected, pct: _pct(got, expected));
}

HabitsTally habitsPeriod(
    List<Habit> habits, List<HabitLog> logs, String fromIso, String toIso, String todayIso, int weekStartIso) {
  var done = 0;
  var expected = 0;
  final ranked = <({Habit habit, int done, int pct})>[];
  for (final h in habits) {
    final t = habitPeriod(h, logs, fromIso, toIso, todayIso, weekStartIso);
    done += t.done;
    expected += t.expected;
    final pct = t.pct;
    if (pct != null) ranked.add((habit: h, done: t.done, pct: pct));
  }
  ranked.sort((a, b) {
    var c = b.pct.compareTo(a.pct);
    if (c == 0) c = b.done.compareTo(a.done);
    if (c == 0) c = a.habit.sortOrder.compareTo(b.habit.sortOrder);
    if (c == 0) c = a.habit.id.compareTo(b.habit.id);
    return c;
  });
  return HabitsTally(
    done: done,
    expected: expected,
    pct: _pct(done, expected),
    top: [for (final r in ranked.take(3)) TopHabit(id: r.habit.id, pct: r.pct)],
  );
}

/// ISO weekday ('1'..'7') -> pct, null where nothing is expected. Weekly habits have no usual days.
Map<String, int?>? weekdayPattern(
    Habit habit, List<HabitLog> logs, String fromIso, String toIso, String todayIso, int weekStartIso) {
  if (habit.freq == 'weekly') return null;
  final today = _date(todayIso);
  var to = _date(toIso);
  if (to.isAfter(today)) to = today;
  final done = _doneDays(habit, logs);
  final got = List<int>.filled(8, 0);
  final expected = List<int>.filled(8, 0);
  for (var d = _date(fromIso); !d.isAfter(to); d = _addDays(d, 1)) {
    final isDone = done.contains(toIsoDate(d));
    if (!_isDue(habit, done, d, weekStartIso) || (d == today && !isDone)) continue;
    expected[d.weekday]++;
    if (isDone) got[d.weekday]++;
  }
  return {for (var w = 1; w <= 7; w++) '$w': _pct(got[w], expected[w])};
}
