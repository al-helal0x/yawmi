// OWNER: Member 4. contracts/today_v2.md §4–5: ticking from the today page, and the free minutes of the button.
// The rules of `dayTasks`, `tasksOfDay` and `freeOptions` are not tested here: they are implemented outside this folder.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/day_tasks.dart';
import 'package:yawmi/features/schedule/schedule_strings.dart';
import 'package:yawmi/features/schedule/today_connect.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

DateTime _at(int h, int m) => DateTime(2026, 11, 16, h, m);

ResolvedBlock _block(DateTime start, DateTime end, {BlockKind kind = BlockKind.other}) =>
    ResolvedBlock(title: 'كتلة', kind: kind, start: start, end: end);

int? _free(DateTime now, List<ResolvedBlock> blocks) =>
    freeMinutesNow(now: now, blocks: blocks, windowStart: _at(6, 0), windowEnd: _at(22, 0), tripMarginMin: 10);

void main() {
  test('tomorrow\'s task is ticked today, stays on its day, and can be un-ticked there', () async {
    final ideas = InMemoryRepo<Idea>(Idea.fromJson);
    final task = await ideas.upsert(Idea.create(title: 'مهمة', kind: IdeaKind.task, status: IdeaStatus.active, remindDate: '2026-11-17'));
    final synced = <IdeaStatus>[];
    Future<void> sync(Idea i) async => synced.add(i.status);
    DayRows rows(Idea row, String dayIso) =>
        cardRows([row], dayIso, '2026-11-16', dayTasks: connectedDayTasks, tasksOfDay: connectedTasksOfDay);

    await toggleDayTask(ideas, task, sync);
    var row = (await ideas.list()).single;
    expect(row.status, IdeaStatus.done);
    expect(row.remindDate, '2026-11-17');
    expect(rows(row, '2026-11-17').done, hasLength(1));
    expect(rows(row, '2026-11-17').open, isEmpty);
    expect(rows(row, '2026-11-16').done, isEmpty);

    await toggleDayTask(ideas, row, sync);
    row = (await ideas.list()).single;
    expect(row.status, IdeaStatus.active);
    expect(synced, [IdeaStatus.done, IdeaStatus.active]);
    expect(rows(row, '2026-11-17').open, hasLength(1));
  });

  test('today\'s open rows are dayTasks().today, a later day\'s are tasksOfDay().open', () {
    final a = Idea.create(title: 'أ', kind: IdeaKind.task, status: IdeaStatus.active);
    final b = Idea.create(title: 'ب', kind: IdeaKind.task, status: IdeaStatus.active);
    DayRows rows(String dayIso) => cardRows(
          [a, b],
          dayIso,
          '2026-11-16',
          dayTasks: (tasks, today) => (today: [a], tomorrow: <Idea>[], doneToday: <Idea>[]),
          tasksOfDay: (tasks, day, today) => (open: [b], done: <DayDoneTask>[(task: a, early: true)]),
        );
    expect(rows('2026-11-16').open.single.id, a.id);
    expect(rows('2026-11-18').open.single.id, b.id);
    expect(rows('2026-11-18').done.single.early, isTrue);
  });

  test('«+ مهمة» passes the date of a day other than today', () {
    expect(newTaskLocation('2026-11-16', '2026-11-16'), '/tasks?new=1');
    expect(newTaskLocation('2026-11-18', '2026-11-16'), '/tasks?new=1&date=2026-11-18');
  });

  test('free minutes: up to the next block or trip margin', () {
    final blocks = [_block(_at(9, 0), _at(10, 0)), _block(_at(12, 0), _at(12, 30), kind: BlockKind.commute)];
    expect(_free(_at(8, 0), blocks), 60);
    expect(_free(_at(10, 0), blocks), 110); // the margin starts at 11:50
    expect(_free(_at(21, 0), blocks), 60); // up to the end of the window
    expect(_free(_at(8, 50), blocks), 10);
    expect(_free(_at(8, 51), blocks), isNull);
    expect(_free(_at(9, 30), blocks), isNull); // running
    expect(_free(_at(11, 55), blocks), isNull); // in the margin
    expect(_free(_at(5, 0), blocks), isNull);
    expect(_free(_at(22, 0), blocks), isNull);
  });

  test('the button text', () {
    expect(ScheduleStrings.freeAsk(10), 'ماذا أفعل في 10 دقائق؟');
    expect(ScheduleStrings.freeAsk(45), 'ماذا أفعل في 45 دقيقة؟');
  });
}
