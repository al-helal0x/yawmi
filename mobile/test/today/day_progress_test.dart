// OWNER: Member 5. «أنجزت X من Y» (contracts/today_v2.md §2).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/today/day_progress.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

const _today = '2026-11-30';

Idea _task(
  String id, {
  IdeaKind kind = IdeaKind.task,
  IdeaStatus status = IdeaStatus.active,
  String? due,
  DateTime? remindAt,
  DateTime? updated,
  DateTime? deleted,
}) =>
    Idea(
      id: id,
      userId: '',
      createdAt: DateTime.utc(2026, 11),
      updatedAt: (updated ?? DateTime(2026, 11, 30, 12)).toUtc(),
      deletedAt: deleted,
      title: id,
      kind: kind,
      status: status,
      remindDate: due,
      remindAt: remindAt?.toUtc(),
    );

const _done = DayStep(status: EventStatus.done);
const _planned = DayStep(status: EventStatus.planned);
const _skipped = DayStep(status: EventStatus.skipped);

List<int> _xy(List<DayStep> steps, List<Idea> tasks) {
  final p = dayProgress(steps, tasks, _today);
  return [p.done, p.total];
}

void main() {
  test('يوم فارغ', () {
    expect(_xy([], []), [0, 0]);
  });

  test('المتخطّى يدخل في المجموع ولا يدخل في المنجز', () {
    expect(_xy([_done, _planned, _skipped], []), [1, 3]);
  });

  test('مهمة غدٍ أُنجزت اليوم تدخل في العددين', () {
    expect(_xy([], [_task('a', status: IdeaStatus.done, due: '2026-12-01')]), [1, 1]);
  });

  test('مهمة بلا موعد أُنجزت اليوم تدخل في العددين', () {
    expect(_xy([], [_task('a', status: IdeaStatus.done)]), [1, 1]);
  });

  test('مهمة أُنجزت في يوم سابق لا تُحسب', () {
    expect(_xy([], [_task('a', status: IdeaStatus.done, due: _today, updated: DateTime(2026, 11, 29, 23, 59))]), [0, 0]);
  });

  test('المفتوحة: المستحقة حتى اليوم فقط', () {
    final tasks = [
      _task('late', due: '2026-11-28'),
      _task('today', due: _today),
      _task('inbox', status: IdeaStatus.inbox, due: _today),
      _task('tomorrow', due: '2026-12-01'),
      _task('undated'),
    ];
    expect(_xy([], tasks), [0, 3]);
  });

  test('تاريخ التذكير يكفي إن غاب remind_date', () {
    final tasks = [
      _task('a', remindAt: DateTime(2026, 11, 30, 23, 30)),
      _task('b', remindAt: DateTime(2026, 12, 1, 0, 30)),
    ];
    expect(_xy([], tasks), [0, 1]);
  });

  test('المحذوفة والمؤرشفة وغير المهام لا تُحسب', () {
    final tasks = [
      _task('deleted', due: _today, deleted: DateTime.utc(2026, 11, 30)),
      _task('archived', status: IdeaStatus.archived, due: _today),
      _task('book', kind: IdeaKind.book, due: _today),
      _task('doneBook', kind: IdeaKind.book, status: IdeaStatus.done),
    ];
    expect(_xy([], tasks), [0, 0]);
  });

  test('الخطوات والمهام معاً', () {
    final tasks = [_task('open', due: _today), _task('done', status: IdeaStatus.done, due: _today)];
    expect(_xy([_done, _skipped, _planned], tasks), [2, 5]);
  });
}
