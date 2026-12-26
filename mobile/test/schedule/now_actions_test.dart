// OWNER: Member 4. contracts/today_v2.md §1: "تم" and "تخطَّ" of the now card, and undo giving the rows back.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/features/schedule/now_actions.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

const _stamp = '2026-11-01T00:00:00Z';

Map<String, dynamic> _row(Map<String, dynamic> j) => {'created_at': _stamp, 'updated_at': _stamp, ...j};

final _date = DateTime(2026, 11, 16); // Monday
final _now = DateTime(2026, 11, 16, 9, 40);

final _prayer = PrayerDay.fromJson(_row({
  'id': 'p', 'date': '2026-11-16', 'latitude': 0, 'longitude': 0, 'method': 3,
  'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20',
}));

final _routine = Routine.fromJson(_row({
  'id': 'r1', 'title': 'محاضرة', 'kind': 'university', 'day_of_week': 1, 'days_mask': 1, 'day_overrides': <String, dynamic>{},
  'start_mode': 'fixed', 'start_time': '09:00', 'end_mode': 'fixed', 'end_time': '10:30', 'active': true, 'learn': false,
}));

/// The blocks of the day as the screen sees them (prayer generation off).
Future<List<ResolvedBlock>> _blocks(Repo<CalEvent> events) async =>
    resolveDay(_date, [_routine], await events.list(), _prayer, UserSettings.create());

Future<ResolvedBlock?> _current(Repo<CalEvent> events, DateTime now) async =>
    currentActionBlock(await _blocks(events), now, windowStart: DateTime(2026, 11, 16, 5), windowEnd: DateTime(2026, 11, 16, 23));

/// Every live row without its write stamp.
Future<List<Map<String, dynamic>>> _rows(Repo<CalEvent> events) async =>
    [for (final e in await events.list()) e.toJson()..remove('updated_at')];

Future<NowUndo?> _finish(Repo<CalEvent> events, ResolvedBlock block) =>
    finishBlock(events: events, block: block, routine: block.routineId == null ? null : _routine, date: _date, prayer: _prayer, now: _now);

CalEvent _event({String? routineId, int hour = 9, int minute = 15}) => CalEvent.create(
      title: 'موعد',
      startsAt: DateTime(2026, 11, 16, hour, minute),
      endsAt: DateTime(2026, 11, 16, 11),
      routineId: routineId,
      isException: routineId != null,
    );

void main() {
  late InMemoryRepo<CalEvent> events;
  setUp(() => events = InMemoryRepo<CalEvent>(CalEvent.fromJson));

  test('current block: none in a gap or outside the window, earliest start wins', () async {
    expect(await _current(events, DateTime(2026, 11, 16, 8)), isNull);
    expect(await _current(events, DateTime(2026, 11, 16, 10, 30)), isNull);
    expect((await _current(events, _now))!.routineId, 'r1');
    await events.upsert(_event());
    expect((await _current(events, _now))!.routineId, 'r1'); // 09:00 starts before 09:15
    final blocks = await _blocks(events);
    expect(currentActionBlock(blocks, _now, windowStart: DateTime(2026, 11, 16, 10), windowEnd: DateTime(2026, 11, 16, 23)), isNull);
  });

  test('done on a routine block adds the occurrence; undo soft-deletes it', () async {
    final block = (await _current(events, _now))!;
    final undo = (await _finish(events, block))!;
    final row = (await events.list()).single;
    expect(row.status, EventStatus.done);
    expect(row.isException, isTrue);
    expect(row.actualEndAt!.toLocal(), _now);
    expect(await _current(events, _now), isNull);

    await undoNowAction(events, undo);
    expect(await events.list(), isEmpty);
    expect((await events.get(row.id))!.deletedAt, isNotNull);
    final back = (await _current(events, _now))!;
    expect(back.eventId, isNull);
    expect(back.end, DateTime(2026, 11, 16, 10, 30));
  });

  test('skip on a routine block hides it for the day; undo brings it back', () async {
    final block = (await _current(events, _now))!;
    final undo = (await skipBlock(events: events, block: block, date: _date))!;
    expect((await events.list()).single.status, EventStatus.skipped);
    expect(await _blocks(events), isEmpty);

    await undoNowAction(events, undo);
    expect(await events.list(), isEmpty);
    expect((await _blocks(events)).single.routineId, 'r1');
  });

  test('a one-off event and an edited day are changed in place, and undo restores the values', () async {
    for (final routineId in [null, 'r1']) {
      for (final skip in [false, true]) {
        events = InMemoryRepo<CalEvent>(CalEvent.fromJson);
        await events.upsert(_event(routineId: routineId, hour: 8, minute: 50)); // starts before the routine
        final before = await _rows(events);
        final block = (await _current(events, _now))!;
        expect(block.eventId, isNotNull);

        final undo = skip ? await skipBlock(events: events, block: block, date: _date) : await _finish(events, block);
        final row = (await events.list()).single; // no second row
        expect(row.status, skip ? EventStatus.skipped : EventStatus.done);
        expect((await _current(events, _now))?.eventId, isNull);

        await undoNowAction(events, undo!);
        expect(await _rows(events), before);
      }
    }
  });

  test('a second tap on a stale block writes nothing', () async {
    final block = (await _current(events, _now))!;
    expect(await _finish(events, block), isNotNull);
    expect(await _finish(events, block), isNull);
    expect((await events.list()).length, 1);

    events = InMemoryRepo<CalEvent>(CalEvent.fromJson);
    expect(await skipBlock(events: events, block: block, date: _date), isNotNull);
    expect(await skipBlock(events: events, block: block, date: _date), isNull);
    expect((await events.list()).length, 1);
  });

  test('undo leaves a row that was deleted in the meantime deleted', () async {
    await events.upsert(_event());
    final block = (await _current(events, DateTime(2026, 11, 16, 10, 45)))!;
    final undo = (await _finish(events, block))!;
    await events.softDelete(block.eventId!);
    await undoNowAction(events, undo);
    expect(await events.list(), isEmpty);
  });
}
