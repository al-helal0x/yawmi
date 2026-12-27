// OWNER: Member 5 (round L). Governing-row writes and the small helpers of «عاداتي».
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/habits/habits_data.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

Habit _habit(String measure, int target) =>
    Habit.create(title: 'x', startDate: '2026-12-01', measure: measure, target: target);

HabitLog _log(String id, int value, String at) => HabitLog.fromJson(
    {'id': id, 'habit_id': 'h', 'date': '2026-12-27', 'value': value, 'created_at': at, 'updated_at': at});

void main() {
  setUp(() => RepoRegistry.register<HabitLog>(InMemoryRepo<HabitLog>(HabitLog.fromJson)));

  test('the first write creates one row, the next one updates it', () async {
    await changeHabitValue('h', '2026-12-27', (v) => v + 1);
    await changeHabitValue('h', '2026-12-27', (v) => v + 1);
    final rows = await repoOf<HabitLog>().list();
    expect(rows.length, 1);
    expect(rows.single.value, 2);
  });

  test('quick taps are all counted and make one row', () async {
    await Future.wait([for (var i = 0; i < 5; i++) changeHabitValue('h', '2026-12-27', (v) => v + 1)]);
    final rows = await repoOf<HabitLog>().list();
    expect(rows.length, 1);
    expect(rows.single.value, 5);
  });

  test('governing row: latest updated_at, then larger id', () {
    final older = _log('z', 1, '2026-12-27T08:00:00Z');
    final newer = _log('a', 2, '2026-12-27T09:00:00Z');
    final tie = _log('b', 3, '2026-12-27T09:00:00Z');
    expect(governingLog([older, newer], 'h', '2026-12-27')?.id, 'a');
    expect(governingLog([tie, older, newer], 'h', '2026-12-27')?.id, 'b');
    expect(governingLog([older], 'h', '2026-12-26'), isNull);
  });

  test('tap: check flips, count adds one', () {
    expect(tappedValue(_habit('check', 1), 0), 1);
    expect(tappedValue(_habit('check', 1), 1), 0);
    expect(tappedValue(_habit('count', 8), 8), 9);
  });

  test('week days follow week_start_day, and the label spans months', () {
    final today = DateTime.utc(2026, 12, 27); // Sunday
    expect(weekRangeLabel(weekDays(today, 7)), '27 ديسمبر – 2 يناير');
    expect(weekRangeLabel(weekDays(today, 1)), '21 – 27 ديسمبر');
    expect(weekDays(today, 6).first, DateTime.utc(2026, 12, 26));
  });

  test('numbers typed with Arabic digits', () {
    expect(parseWholeNumber('١٥'), 15);
    expect(parseWholeNumber(' 8 '), 8);
    expect(parseWholeNumber('-1'), isNull);
    expect(parseWholeNumber(''), isNull);
  });

  test('weeks of a month are clipped to it and stop at today', () {
    final month = DateTime.utc(2026, 12, 1); // Tuesday
    final weeks = monthWeeks(month, DateTime.utc(2026, 12, 14), 7);
    expect(weeks.length, 3);
    expect(weeks.first.from, month);
    expect(weeks.first.to, DateTime.utc(2026, 12, 5));
    expect(weeks.last.from, DateTime.utc(2026, 12, 13));
    expect(monthWeeks(month, DateTime.utc(2027, 1, 20), 7).last.to, DateTime.utc(2026, 12, 31));
  });

  test('done days of a month start at start_date and end at today', () {
    final habit = _habit('check', 1).copyWithJson({'id': 'h', 'start_date': '2026-12-10'});
    final logs = [
      for (final d in ['2026-12-09', '2026-12-10', '2026-12-27', '2026-12-28'])
        HabitLog.create(habitId: 'h', date: d, value: 1),
    ];
    expect(doneDaysIn(habit, logs, DateTime.utc(2026, 12, 1), DateTime.utc(2026, 12, 27)), 2);
  });
}
