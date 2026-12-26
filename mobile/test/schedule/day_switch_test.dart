// OWNER: Member 4. contracts/today_v2.md §4: the switch «اليوم» · «غداً» · «يوم آخر».
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/day_switch.dart';

void main() {
  final now = DateTime(2026, 12, 31, 23, 59);
  final today = DateTime(2026, 12, 31);

  test('nothing picked is today', () {
    expect(shownDay(null, now), today);
    expect(dayTabOf(today, now), DayTab.today);
  });

  test('no day before today', () {
    expect(pickDay(DateTime(2026, 12, 30), now), isNull);
    expect(pickDay(DateTime(2026, 12, 31, 8, 0), now), isNull);
    expect(shownDay(DateTime(2026, 12, 30), now), today);
  });

  test('tomorrow is highlighted however it was reached, across the year', () {
    final picked = pickDay(addDays(today, 1), now);
    expect(picked, DateTime(2027, 1, 1));
    expect(dayTabOf(shownDay(picked, now), now), DayTab.tomorrow);
    expect(dayTabOf(DateTime(2027, 1, 2), now), DayTab.other);
  });

  test('after midnight the picked day becomes today, then returns to today once past', () {
    final picked = pickDay(DateTime(2027, 1, 1), now);
    final midnight = DateTime(2027, 1, 1);
    expect(shownDay(picked, midnight), DateTime(2027, 1, 1));
    expect(dayTabOf(shownDay(picked, midnight), midnight), DayTab.today);
    final later = DateTime(2027, 1, 2, 0, 1);
    expect(shownDay(picked, later), DateTime(2027, 1, 2));
  });
}
