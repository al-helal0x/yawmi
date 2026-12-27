// OWNER: Member 5 (round L). Reading and writing habit values through the repos, plus small date helpers. No widgets.
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import 'habit_logic.dart';
import 'habits_strings.dart';

/// The governing row of (habit, day), or null when there is none.
HabitLog? governingLog(List<HabitLog> logs, String habitId, String date) {
  HabitLog? best;
  for (final log in logs) {
    if (log.habitId != habitId || log.date != date || log.deletedAt != null) continue;
    if (best == null || supersedes(log, best)) best = log;
  }
  return best;
}

final Map<String, Future<void>> _pending = {};

/// Writes `next(current value)` to the governing row, creating the row if there is none.
/// Writes to the same (habit, day) run one after another, so quick taps are all counted.
Future<void> changeHabitValue(String habitId, String date, int Function(int current) next) {
  final key = '$habitId|$date';
  final previous = _pending[key];
  Future<void> write() async {
    if (previous != null) {
      try {
        await previous;
      } catch (_) {} // the earlier caller already got that error
    }
    final repo = repoOf<HabitLog>();
    final row = governingLog(await repo.list(), habitId, date);
    final value = next(row?.value ?? 0);
    await repo.upsert(row == null
        ? HabitLog.create(habitId: habitId, date: date, value: value)
        : row.copyWithJson({'value': value}));
  }

  final run = write();
  _pending[key] = run;
  return run.whenComplete(() {
    if (identical(_pending[key], run)) _pending.remove(key);
  });
}

/// One tap on a day: `check` flips 0/1, `count` adds one. `minutes` is typed in, not tapped.
int tappedValue(Habit habit, int current) {
  if (habit.measure == 'count') return current + 1;
  return current >= habit.target ? 0 : 1;
}

/// Habits shown in the list: live and active, by sort_order then id.
List<Habit> listedHabits(List<Habit> habits) => habits.where((h) => h.active && h.deletedAt == null).toList()
  ..sort((a, b) {
    final order = a.sortOrder.compareTo(b.sortOrder);
    return order != 0 ? order : a.id.compareTo(b.id);
  });

/// The seven days (UTC dates) of the week that holds [today].
List<DateTime> weekDays(DateTime today, int weekStartIso) {
  final back = (today.weekday - weekStartIso) % 7;
  return [for (var i = 0; i < 7; i++) DateTime.utc(today.year, today.month, today.day - back + i)];
}

/// '20 – 26 ديسمبر', or '27 ديسمبر – 2 يناير' across two months.
String weekRangeLabel(List<DateTime> days) {
  final a = days.first;
  final b = days.last;
  final end = '${b.day} ${HabitsStrings.months[b.month - 1]}';
  if (a.month == b.month) return '${a.day} – $end';
  return '${a.day} ${HabitsStrings.months[a.month - 1]} – $end';
}

/// The weeks of [month] that have started by [today], each clipped to the month.
List<({DateTime from, DateTime to})> monthWeeks(DateTime month, DateTime today, int weekStartIso) {
  final first = DateTime.utc(month.year, month.month, 1);
  final last = DateTime.utc(month.year, month.month + 1, 0);
  final weeks = <({DateTime from, DateTime to})>[];
  var start = weekDays(first, weekStartIso).first;
  while (!start.isAfter(last) && !start.isAfter(today)) {
    final end = DateTime.utc(start.year, start.month, start.day + 6);
    weeks.add((from: start.isBefore(first) ? first : start, to: end.isAfter(last) ? last : end));
    start = DateTime.utc(start.year, start.month, start.day + 7);
  }
  return weeks;
}

/// Days of [month], from start_date to [today], on which the target was reached.
int doneDaysIn(Habit habit, List<HabitLog> logs, DateTime month, DateTime today) {
  final last = DateTime.utc(month.year, month.month + 1, 0);
  var count = 0;
  for (var day = 1; day <= last.day; day++) {
    final d = DateTime.utc(month.year, month.month, day);
    final date = toIsoDate(d);
    if (d.isAfter(today) || date.compareTo(habit.startDate) < 0) continue;
    if ((governingLog(logs, habit.id, date)?.value ?? 0) >= habit.target) count++;
  }
  return count;
}

/// Whole number typed with Western or Arabic digits, or null.
int? parseWholeNumber(String text) {
  var s = text.trim();
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(String.fromCharCode(0x0660 + i), '$i').replaceAll(String.fromCharCode(0x06F0 + i), '$i');
  }
  if (!RegExp(r'^[0-9]{1,6}$').hasMatch(s)) return null;
  return int.parse(s);
}
