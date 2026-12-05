// OWNER: Member 4. ONE routine over many days: mask/override editing helpers and occurrence events.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/features/schedule/routine_logic.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-01-01T00:00:00Z';

Routine _uni() => Routine.fromJson({
      'id': 'r1', 'created_at': _stamp, 'updated_at': _stamp, 'title': 'الجامعة', 'kind': 'university', 'day_of_week': 1, 'days_mask': 65,
      'day_overrides': {'1': {'end_time': '14:45'}}, 'start_mode': 'fixed', 'start_time': '08:35', 'end_mode': 'fixed', 'end_time': '13:30',
    });

PrayerDay _p(String d) => PrayerDay.fromJson({
      'id': 'p', 'created_at': _stamp, 'updated_at': _stamp, 'date': d, 'latitude': 0, 'longitude': 0, 'method': 3,
      'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20',
    });

void main() {
  test('mask <-> days, lowest day, legacy day_of_week', () {
    expect(maskOfDays({1, 7}), 65);
    expect(maskOfDays({1, 2, 3, 4, 5, 6, 7}), 127);
    expect(maskOfDays({3}), 4);
    expect(daysOfRoutine(_uni()), {1, 7});
    expect(daysOfRoutine(Routine.fromJson({..._uni().toJson(), 'days_mask': null, 'day_of_week': 6})), {6});
    expect(daysOfRoutine(Routine.fromJson({..._uni().toJson(), 'days_mask': 0, 'day_of_week': 2})), {2});
    expect(lowestDay({5, 2, 7}), 2);
  });

  test('effective fields merge the weekday override; diff keeps only what changed', () {
    final r = _uni();
    expect(effectiveFieldsOf(r, 1)['end_time'], '14:45');
    expect(effectiveFieldsOf(r, 7)['end_time'], '13:30');
    final base = baseFieldsOf(r);
    final edited = {...effectiveFieldsOf(r, 7), 'end_time': '12:00', 'title': 'جامعة (الأحد)'};
    expect(overrideDiff(base, edited), {'end_time': '12:00', 'title': 'جامعة (الأحد)'});
    expect(overrideDiff(base, base), isEmpty);
  });

  test('buildOverrides: replaces visited days, keeps others, drops unticked days, writes active:false', () {
    final r = _uni();
    final base = baseFieldsOf(r);
    // visit Sunday (7): new end time; Monday keeps its existing override; Wednesday (3) is new and switched off
    final out = buildOverrides(
      existing: r.dayOverrides,
      days: {1, 3, 7},
      base: base,
      editedByDay: {7: {...base, 'end_time': '12:00'}},
      offDays: {3},
    );
    expect(out, {'1': {'end_time': '14:45'}, '3': {'active': false}, '7': {'end_time': '12:00'}});
    // unticking Monday removes its bit AND its override
    final out2 = buildOverrides(existing: r.dayOverrides, days: {7}, base: base, editedByDay: const {}, offDays: const {});
    expect(out2, isEmpty);
    // an override reset to the base values disappears
    final out3 = buildOverrides(existing: r.dayOverrides, days: {1, 7}, base: base, editedByDay: {1: base}, offDays: const {});
    expect(out3, isEmpty);
  });

  test('a saved edit changes every view at once: nothing is copied per day', () {
    final r = Routine.fromJson({
      ..._uni().toJson(),
      'day_overrides': buildOverrides(existing: const {}, days: {1, 7}, base: baseFieldsOf(_uni()), editedByDay: {7: {...baseFieldsOf(_uni()), 'end_time': '12:00'}}, offDays: const {}),
    });
    expect(effectiveRoutine(r, 7).endTime, '12:00');
    expect(effectiveRoutine(r, 1).endTime, '13:30');
  });

  test('occurrence event stores the BASELINE plan (no learned shift) and the actual times', () {
    final r = _uni();
    final d = DateTime(2026, 11, 16); // Monday: override end 14:45
    final e = buildOccurrenceEvent(routine: r, date: d, prayer: _p('2026-11-16'), actualStart: DateTime(2026, 11, 16, 8, 40), actualEnd: DateTime(2026, 11, 16, 14, 30))!;
    expect(e.isException, true);
    expect(e.status, EventStatus.done);
    expect(e.routineId, 'r1');
    expect(e.startsAt.toLocal(), DateTime(2026, 11, 16, 8, 35));
    expect(e.endsAt.toLocal(), DateTime(2026, 11, 16, 14, 45));
    expect(e.actualStartAt!.toLocal(), DateTime(2026, 11, 16, 8, 40));
    expect(e.actualEndAt!.toLocal(), DateTime(2026, 11, 16, 14, 30));
    expect(e.title, 'الجامعة');
    expect(e.kind, BlockKind.university);
    // not a day of this routine
    expect(buildOccurrenceEvent(routine: r, date: DateTime(2026, 11, 17), prayer: _p('2026-11-17'), actualStart: DateTime(2026, 11, 17, 9), actualEnd: DateTime(2026, 11, 17, 10)), isNull);
  });

  test('the next day shows actual times and the learned average from that occurrence', () {
    final r = Routine.fromJson({..._uni().toJson(), 'day_overrides': {}, 'end_time': '20:10', 'start_time': '19:30', 'days_mask': 1});
    final d1 = DateTime(2026, 11, 2);
    final occ = buildOccurrenceEvent(routine: r, date: d1, prayer: _p('2026-11-02'), actualStart: DateTime(2026, 11, 2, 19, 30), actualEnd: DateTime(2026, 11, 2, 20, 0))!;
    final next = resolveDay(DateTime(2026, 11, 9), [r], [occ], _p('2026-11-09'), UserSettings.fromJson({'id': 's', 'created_at': _stamp, 'updated_at': _stamp}));
    expect(next.single.end, DateTime(2026, 11, 9, 20, 5)); // plan 20:10, one early finish (-10) -> -5
    expect(learnedLabel(DateTime(2026, 11, 9, 20, 10), -5), 'المخطط 20:10 · المتوسط 20:05');
    expect(learnedLabel(DateTime(2026, 11, 9, 20, 10), 0), isNull);
    final sameDay = resolveDay(d1, [r], [occ], _p('2026-11-02'), UserSettings.fromJson({'id': 's', 'created_at': _stamp, 'updated_at': _stamp}));
    expect(sameDay.single.end, DateTime(2026, 11, 2, 20, 0)); // that day shows what happened
  });
}
