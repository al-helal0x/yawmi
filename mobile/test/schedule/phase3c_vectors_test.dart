// OWNER: Member 4. Phase 3c: rule L (strictly earlier days only), rule T (done/planned anchor exception keeps the
// legs) and rule K (tasks.json), read from the shared vectors.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/features/schedule/tasks_panel_logic.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-01-01T00:00:00Z';
Map<String, dynamic> _vec(String name) => jsonDecode(File('../contracts/test_vectors/$name.json').readAsStringSync()) as Map<String, dynamic>;
String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String _utc(String local) => DateTime.parse(local).toUtc().toIso8601String();

Routine _routine(Map<String, dynamic> j) => Routine.fromJson({'created_at': _stamp, 'updated_at': _stamp, ...j});
CalEvent _event(Map<String, dynamic> j) => CalEvent.fromJson({
      'created_at': _stamp,
      'updated_at': _stamp,
      ...j,
      'starts_at': _utc(j['starts_at'] as String),
      'ends_at': _utc(j['ends_at'] as String),
      if (j['actual_start_at'] != null) 'actual_start_at': _utc(j['actual_start_at'] as String),
      if (j['actual_end_at'] != null) 'actual_end_at': _utc(j['actual_end_at'] as String),
    });
PrayerDay _prayerOf(Map<String, dynamic> t, String d) => PrayerDay.fromJson({
      'id': 'p-$d', 'created_at': _stamp, 'updated_at': _stamp, 'date': d, 'latitude': 0, 'longitude': 0, 'method': 3,
      'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20', ...t,
    });
UserSettings _settings() => UserSettings.fromJson({'id': 's', 'created_at': _stamp, 'updated_at': _stamp});

List<List<String>> _blocks(List<ResolvedBlock> bl) {
  final l = [for (final b in bl) [b.title, _hhmm(b.start), _hhmm(b.end)]];
  l.sort((a, b) {
    final c = a[1].compareTo(b[1]);
    return c != 0 ? c : a[2].compareTo(b[2]);
  });
  return l;
}

void main() {
  group('rule L — routine_learning.json (only EARLIER days teach)', () {
    final fe = _vec('routine_learning')['from_events'] as Map<String, dynamic>;
    final routine = _routine(Map<String, dynamic>.from(fe['routine'] as Map));
    final times = fe['prayer_times'] as Map<String, dynamic>;
    final cases = fe['cases'] as List;

    test('the vector has the new "dated AFTER" case', () => expect(cases.any((c) => (c['name'] as String).contains('AFTER')), true));

    for (final c in cases) {
      test(c['name'] as String, () {
        final events = [for (final e in c['events'] as List) _event(Map<String, dynamic>.from(e as Map))];
        final date = c['date'] as String;
        final bl = resolveDay(DateTime.parse(date), [routine], events, _prayerOf(Map<String, dynamic>.from(times[date] as Map), date), _settings());
        expect(bl.isEmpty ? null : _hhmm(bl.first.end), c['expected_end']);
      });
    }

    test('before: strictly earlier calendar days; the same day and later days are ignored', () {
      CalEvent occ(String day, String actual) => _event({
            'id': 'o$day', 'routine_id': 'h1', 'is_exception': true, 'status': 'done', 'title': 'x', 'kind': 'commute',
            'starts_at': '${day}T19:30', 'ends_at': '${day}T20:10', 'actual_end_at': '${day}T$actual',
          });
      final ev = [occ('2026-11-02', '20:00'), occ('2026-11-16', '19:00'), occ('2026-11-23', '19:00')]; // Mondays
      final monday = DateTime(2026, 11, 16);
      expect(occurrenceDeviations('h1', 1, ev, before: monday), [-10]); // the 16th itself and the 23rd are out
      expect(occurrenceDeviations('h1', 1, ev, before: DateTime(2026, 11, 23)), [-10, -70]);
      expect(occurrenceDeviations('h1', 1, ev), [-10, -70, -70]); // no limit (diagnostics only)
      expect(learnedShiftFor(routine, 1, ev, before: monday), -5);
      // a later occurrence never changes an earlier day
      final without = resolveDay(monday, [routine], [ev.first], _prayerOf({}, '2026-11-16'), _settings()).single.end;
      final withLater = resolveDay(monday, [routine], [ev.first, ev[2]], _prayerOf({}, '2026-11-16'), _settings()).single.end;
      // (the occurrence of the 16th itself replaces the block that day and shows what happened: 19:00)
      expect(resolveDay(monday, [routine], ev, _prayerOf({}, '2026-11-16'), _settings()).single.end, DateTime(2026, 11, 16, 19));
      expect(withLater, without);
    });
  });

  group('rule T — routine_trips.json (done/planned anchor exception keeps the legs)', () {
    final v = _vec('routine_trips');
    final routines = [for (final r in v['routines'] as List) _routine(r as Map<String, dynamic>)];
    final events = [for (final e in v['events'] as List) _event(e as Map<String, dynamic>)];
    final times = v['prayer_times'] as Map<String, dynamic>;
    for (final c in v['cases'] as List) {
      final date = c['date'] as String;
      test(date, () {
        final bl = resolveDay(DateTime.parse(date), routines, events, _prayerOf(Map<String, dynamic>.from(times[date] as Map), date), _settings());
        expect(_blocks(bl), [for (final b in c['expected_blocks'] as List) List<String>.from(b as List)]);
      });
    }

    test('2026-11-29: the DONE anchor event (13:10) moves the return leg earlier; 11-30: the PLANNED one moves both legs', () {
      final bl = resolveDay(DateTime(2026, 11, 29), routines, events, _prayerOf({}, '2026-11-29'), _settings());
      expect(_blocks(bl).last, ['رحلة: الجامعة ← البيت', '13:10', '15:40']);
      final bl2 = resolveDay(DateTime(2026, 11, 30), routines, events, _prayerOf({}, '2026-11-30'), _settings());
      expect(_blocks(bl2).first, ['رحلة: البيت ← الجامعة', '07:00', '09:00']);
    });

    test('a SKIPPED anchor exception or a missing anchor routine hides the legs (11-23)', () {
      expect(resolveDay(DateTime(2026, 11, 23), routines, events, _prayerOf({}, '2026-11-23'), _settings()), isEmpty);
      // exception whose routine does not apply that weekday (Tuesday): nothing glues
      final tue = _event({'id': 'x', 'routine_id': 'r-uni', 'is_exception': true, 'status': 'planned', 'title': 'x', 'kind': 'other', 'starts_at': '2026-11-17T09:00', 'ends_at': '2026-11-17T10:00'});
      final bl = resolveDay(DateTime(2026, 11, 17), routines, [tue], _prayerOf({}, '2026-11-17'), _settings());
      expect(bl.where((b) => b.title.startsWith('رحلة')).isEmpty, true);
    });

    test('an exception on the LEG itself (skipped) hides only that leg, even when the anchor is replaced', () {
      final legSkip = _event({'id': 'ls', 'routine_id': 't-back', 'is_exception': true, 'status': 'skipped', 'title': 'x', 'kind': 'other', 'starts_at': '2026-11-29T13:10', 'ends_at': '2026-11-29T15:40'});
      final bl = resolveDay(DateTime(2026, 11, 29), routines, [...events, legSkip], _prayerOf({}, '2026-11-29'), _settings());
      expect(_blocks(bl).map((b) => b[0]).toList(), ['رحلة: البيت ← الجامعة', 'الدوام (أُنجز)']);
    });
  });

  group('rule K — tasks.json', () {
    final v = _vec('tasks');
    final today = DateTime.parse(v['today'] as String);
    final ideas = [
      for (final t in v['tasks'] as List)
        Idea.fromJson({
          'created_at': _stamp,
          'updated_at': _stamp,
          ...Map<String, dynamic>.from(t as Map),
          // the vector's non-task example uses kind 'idea', which is not an IdeaKind here: any non-task kind will do
          if (t['kind'] != 'task') 'kind': 'other',
        })
    ];

    test('expected_open_order', () {
      expect(orderOpenTasks(ideas, today).map((e) => e.id).toList(), List<String>.from(v['expected_open_order'] as List));
    });

    test('expected_urgent (priority >= 3, open only)', () {
      expect(urgentOpenTasks(ideas, today).map((e) => e.id).toList(), List<String>.from(v['expected_urgent'] as List));
    });

    test('inbox counts as open; done, archived and non-task kinds do not', () {
      final open = ideas.where(isOpenTask).map((e) => e.id).toSet();
      expect(open, {'t1', 't2', 't3', 't4', 't5', 't9', 't10'});
      expect(isOpenTask(ideas.firstWhere((e) => e.id == 't3')), true); // inbox
    });

    test('the order does not depend on the input order', () {
      final shuffled = [...ideas.reversed];
      expect(orderOpenTasks(shuffled, today).map((e) => e.id).toList(), List<String>.from(v['expected_open_order'] as List));
    });
  });
}
