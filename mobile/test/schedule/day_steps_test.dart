// OWNER: Member 4. contracts/today_v2.md §2: which blocks are steps and the state of each.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/day_steps.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final _date = DateTime(2026, 11, 16);
DateTime _at(int h, [int m = 0]) => DateTime(2026, 11, 16, h, m);

ResolvedBlock _block(String title, int from, int to, {BlockKind kind = BlockKind.other, String? routineId, String? eventId}) =>
    ResolvedBlock(title: title, kind: kind, start: _at(from), end: _at(to), routineId: routineId, eventId: eventId);

CalEvent _event(String title, int from, EventStatus status, {BlockKind kind = BlockKind.other, String? routineId}) => CalEvent.create(
      title: title,
      kind: kind,
      startsAt: _at(from),
      endsAt: _at(from + 1),
      status: status,
      routineId: routineId,
      isException: routineId != null,
    );

List<DayStep> _steps(List<ResolvedBlock> blocks, List<CalEvent> events) => daySteps(date: _date, blocks: blocks, events: events, now: _at(12));

void main() {
  test('the four states, and a past block with nothing written stays unmarked', () {
    final done = _event('منجز', 8, EventStatus.done);
    final steps = _steps([
      _block('مضى', 7, 8),
      _block('منجز', 8, 9, eventId: done.id),
      _block('جار', 11, 13),
      _block('لاحق', 14, 15),
    ], [done, _event('متخطى', 10, EventStatus.skipped)]);
    expect([for (final s in steps) s.title], ['مضى', 'منجز', 'متخطى', 'جار', 'لاحق']);
    expect([for (final s in steps) s.status],
        [DayStepStatus.unrecorded, DayStepStatus.done, DayStepStatus.skipped, DayStepStatus.now, DayStepStatus.upcoming]);
  });

  test('prayers and travel are not steps, stored or skipped', () {
    final steps = _steps([
      _block('صلاة', 11, 13, kind: BlockKind.prayer),
      _block('طريق', 13, 14, kind: BlockKind.commute),
    ], [
      _event('صلاة', 9, EventStatus.skipped, kind: BlockKind.prayer),
      _event('طريق', 10, EventStatus.skipped, kind: BlockKind.commute),
    ]);
    expect(steps, isEmpty);
  });

  test('a routine is listed once', () {
    final twice = [
      _event('رياضة', 9, EventStatus.skipped, routineId: 'r1'),
      _event('رياضة', 9, EventStatus.skipped, routineId: 'r1'),
    ];
    expect(_steps([], twice).length, 1);
    // the plan still shows that routine (moved today): the skipped row adds nothing
    final shown = _steps([_block('رياضة', 14, 15, routineId: 'r1', eventId: 'e')], twice);
    expect(shown.single.status, DayStepStatus.upcoming);
  });

  test('a deleted row and another day add nothing', () {
    final deleted = _event('محذوف', 9, EventStatus.skipped).copyWithJson({'deleted_at': '2026-11-16T07:00:00Z'});
    final other = CalEvent.create(title: 'أمس', startsAt: DateTime(2026, 11, 15, 9), endsAt: DateTime(2026, 11, 15, 10), status: EventStatus.skipped);
    expect(_steps([], [deleted, other]), isEmpty);
  });
}
