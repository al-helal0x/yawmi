// OWNER: Member 5 (round K). `?date=` of the tasks page (contracts/today_v2.md §4).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/ideas/task_logic.dart';

const _today = '2026-12-30';

void main() {
  test('تاريخ صحيح: اليوم أو بعده', () {
    for (final d in [_today, '2026-12-31', '2027-01-04', '2028-02-29']) {
      expect(newTaskDate(d, _today), d, reason: d);
    }
  });

  test('تاريخ غير صحيح يُتجاهل', () {
    for (final d in ['', 'غداً', '2027-1-4', '20270104', '2027-02-30', '2027-13-01', '2027-01-04T10:00:00', ' 2027-01-04']) {
      expect(newTaskDate(d, _today), null, reason: d);
    }
  });

  test('تاريخ ماضٍ يُتجاهل', () {
    expect(newTaskDate('2026-12-29', _today), null);
    expect(newTaskDate('2025-12-31', _today), null);
  });

  test('بلا date', () {
    expect(newTaskDate(null, _today), null);
  });
}
