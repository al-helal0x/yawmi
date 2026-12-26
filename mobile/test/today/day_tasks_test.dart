// OWNER: Member 5. «اليوم / غداً» (contracts/today_v2.md §4).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/today/day_tasks.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

const _today = '2026-11-30';

Idea _task(
  String id, {
  IdeaStatus status = IdeaStatus.active,
  IdeaKind kind = IdeaKind.task,
  String? due,
  DateTime? remindAt,
  int priority = 0,
  int created = 1,
  DateTime? updated,
  DateTime? deleted,
}) =>
    Idea(
      id: id,
      userId: '',
      createdAt: DateTime.utc(2026, 11, created),
      updatedAt: (updated ?? DateTime(2026, 11, 30, 12)).toUtc(),
      deletedAt: deleted,
      title: id,
      kind: kind,
      status: status,
      priority: priority,
      remindDate: due,
      remindAt: remindAt?.toUtc(),
    );

List<String> _ids(List<Idea> l) => [for (final t in l) t.id];

void main() {
  test('لا مهام', () {
    final r = dayTasks([], _today);
    expect(r.today, isEmpty);
    expect(r.tomorrow, isEmpty);
    expect(r.doneToday, isEmpty);
  });

  test('المتأخر ومهام اليوم أولاً ثم ما لا موعد له', () {
    final r = dayTasks([
      _task('undatedUrgent', priority: 3, created: 9),
      _task('late', due: '2026-11-02', created: 2),
      _task('undated', created: 8),
      _task('today', due: _today, created: 5),
      _task('urgentToday', due: _today, priority: 3),
    ], _today);
    expect(_ids(r.today), ['urgentToday', 'today', 'late', 'undatedUrgent', 'undated']);
    expect(r.tomorrow, isEmpty);
  });

  test('الغد بموعده أو بتاريخ تذكيره، وما بعده لا يظهر', () {
    final r = dayTasks([
      _task('date', due: '2026-12-01', created: 2),
      _task('at', remindAt: DateTime(2026, 12, 1, 0, 30), created: 3),
      _task('later', due: '2026-12-02'),
      _task('urgent', due: '2026-12-01', priority: 3),
    ], _today);
    expect(_ids(r.tomorrow), ['urgent', 'at', 'date']);
    expect(r.today, isEmpty);
  });

  test('الغد في آخر الشهر وآخر السنة', () {
    for (final pair in [
      ['2026-12-31', '2027-01-01'],
      ['2027-02-28', '2027-03-01'],
      ['2028-02-28', '2028-02-29'],
      ['2027-03-27', '2027-03-28'],
      ['2027-10-30', '2027-10-31'],
    ]) {
      expect(_ids(dayTasks([_task('a', due: pair[1])], pair[0]).tomorrow), ['a'], reason: pair[0]);
    }
  });

  test('المنجز اليوم وحده، الأحدث أولاً', () {
    final r = dayTasks([
      _task('early', status: IdeaStatus.done, due: '2026-12-01', updated: DateTime(2026, 11, 30, 8)),
      _task('late', status: IdeaStatus.done, updated: DateTime(2026, 11, 30, 20)),
      _task('yesterday', status: IdeaStatus.done, updated: DateTime(2026, 11, 29, 23)),
    ], _today);
    expect(_ids(r.doneToday), ['late', 'early']);
    expect(r.today, isEmpty);
    expect(r.tomorrow, isEmpty);
  });

  test('المحذوفة والمؤرشفة وغير المهام لا تظهر', () {
    final r = dayTasks([
      _task('deleted', due: _today, deleted: DateTime.utc(2026, 11, 30)),
      _task('archived', status: IdeaStatus.archived),
      _task('book', kind: IdeaKind.book),
    ], _today);
    expect(r.today, isEmpty);
    expect(r.doneToday, isEmpty);
  });
}
