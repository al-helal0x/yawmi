// OWNER: Member 4. contracts/today_v2.md §3: the input of `lateShift`, writing its changes as day exceptions, one undo.
// The changes are written here by hand: `lateShift` has its own vector test.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/features/schedule/late_apply.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

const _stamp = '2026-11-01T00:00:00Z';
Map<String, dynamic> _row(Map<String, dynamic> j) => {'created_at': _stamp, 'updated_at': _stamp, ...j};

final _date = DateTime(2026, 11, 16); // Monday

final _prayer = PrayerDay.fromJson(_row({
  'id': 'p', 'date': '2026-11-16', 'latitude': 0, 'longitude': 0, 'method': 3,
  'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20',
}));

Routine _routine(String id, String kind, String start, String end) => Routine.fromJson(_row({
      'id': id, 'title': id, 'kind': kind, 'day_of_week': 1, 'days_mask': 1, 'day_overrides': <String, dynamic>{},
      'start_mode': 'fixed', 'start_time': start, 'end_mode': 'fixed', 'end_time': end, 'active': true, 'learn': false,
    }));

final _routines = [_routine('review', 'other', '09:00', '10:00'), _routine('class', 'university', '12:00', '13:00')];

Future<List<ResolvedBlock>> _blocks(Repo<CalEvent> events) async =>
    resolveDay(_date, _routines, await events.list(), _prayer, UserSettings.create());

Future<List<Map<String, dynamic>>> _rows(Repo<CalEvent> events) async =>
    [for (final e in await events.list()) e.toJson()..remove('updated_at')];

void main() {
  late InMemoryRepo<CalEvent> events;
  setUp(() async {
    events = InMemoryRepo<CalEvent>(CalEvent.fromJson);
    // a one-off event tied to a prayer
    await events.upsert(CalEvent.create(
      title: 'زيارة',
      startsAt: DateTime(2026, 11, 16, 14, 45),
      endsAt: DateTime(2026, 11, 16, 15, 45),
      anchorPrayer: PrayerName.asr,
      anchorOffsetMin: 15,
    ));
  });

  test('input fields; routines of study are fixed, one-off events too, and a flip turns one over', () async {
    final items = lateItems(await _blocks(events), await events.list());
    final input = lateInput(_date, items, const {});
    expect([for (final b in input) b.start], [540, 720, 885]);
    expect([for (final b in input) b.end], [600, 780, 945]);
    expect([for (final b in input) b.fixed], [false, true, true]);
    expect([for (final b in input) b.status], ['planned', 'planned', 'planned']);
    expect([for (final b in lateInput(_date, items, {items[0].id, items[1].id})) b.fixed], [true, false, true]);
  });

  test('apply writes day exceptions, and one undo takes all of them back', () async {
    final before = await _rows(events);
    final items = lateItems(await _blocks(events), await events.list());
    expect(await _rows(events), before); // preparing the preview writes nothing

    final undo = (await applyLate(events: events, date: _date, items: items, changes: [
      (id: items[0].id, start: 570, end: 630),
      (id: items[2].id, start: 915, end: 975),
    ]))!;
    final moved = await _blocks(events);
    expect([for (final b in moved) b.start], [DateTime(2026, 11, 16, 9, 30), DateTime(2026, 11, 16, 12), DateTime(2026, 11, 16, 15, 15)]);
    expect((await events.list()).where((e) => e.isException).single.routineId, 'review');

    await undo.undo(events);
    expect(await _rows(events), before);
    expect((await _blocks(events)).first.start, DateTime(2026, 11, 16, 9));
  });

  test('no changes, nothing written', () async {
    final before = await _rows(events);
    final items = lateItems(await _blocks(events), await events.list());
    expect(await applyLate(events: events, date: _date, items: items, changes: const []), isNull);
    expect(await _rows(events), before);
  });
}
