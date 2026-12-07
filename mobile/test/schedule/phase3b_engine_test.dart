// OWNER: Member 4. Phase 3b: rule T (trips glued to a routine, routine_trips.json) and rule W + skipped
// (day_rules.json), plus the rules the vectors state in words.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/compute_gaps.dart';
import 'package:yawmi/features/schedule/engine/ledger.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-01-01T00:00:00Z';

Map<String, dynamic> _vec(String name) => jsonDecode(File('../contracts/test_vectors/$name.json').readAsStringSync()) as Map<String, dynamic>;
String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String _utc(String local) => DateTime.parse(local).toUtc().toIso8601String();

Routine _routine(Map<String, dynamic> j) => Routine.fromJson({'created_at': _stamp, 'updated_at': _stamp, ...j});
CalEvent _event(Map<String, dynamic> j) =>
    CalEvent.fromJson({'created_at': _stamp, 'updated_at': _stamp, ...j, 'starts_at': _utc(j['starts_at'] as String), 'ends_at': _utc(j['ends_at'] as String)});

PrayerDay _prayerOf(Map<String, dynamic> times, String date) => PrayerDay.fromJson({
      'id': 'p-$date', 'created_at': _stamp, 'updated_at': _stamp, 'date': date, 'latitude': 0, 'longitude': 0, 'method': 3,
      'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20',
      ...times,
    });

UserSettings _settings(Map<String, dynamic> j) => UserSettings.fromJson({'id': 's', 'created_at': _stamp, 'updated_at': _stamp, ...j});

List<List<String>> _blocks(List<ResolvedBlock> bl) {
  final l = [for (final b in bl) [b.title, _hhmm(b.start), _hhmm(b.end)]];
  l.sort((a, b) {
    final c = a[1].compareTo(b[1]);
    return c != 0 ? c : a[2].compareTo(b[2]);
  });
  return l;
}

int _min(DateTime d, DateTime day) => d.difference(DateTime(day.year, day.month, day.day)).inMinutes;

void main() {
  group('routine_trips.json (rule T)', () {
    final v = _vec('routine_trips');
    final routines = [for (final r in v['routines'] as List) _routine(r as Map<String, dynamic>)];
    final events = [for (final e in v['events'] as List) _event(e as Map<String, dynamic>)];
    final times = v['prayer_times'] as Map<String, dynamic>;

    for (final c in v['cases'] as List) {
      final date = c['date'] as String;
      test(date, () {
        final bl = resolveDay(DateTime.parse(date), routines, events, _prayerOf(Map<String, dynamic>.from(times[date] as Map), date), _settings({}));
        expect(_blocks(bl), [for (final b in c['expected_blocks'] as List) List<String>.from(b as List)]);
      });
    }

    test('seven cases: normal, Monday override, no day, own skipped leg, skipped anchor, done anchor, planned anchor', () => expect((v['cases'] as List).length, 7));

    Routine leg(String id) => routines.firstWhere((r) => r.id == id);
    final d = DateTime(2026, 11, 15);
    final p = _prayerOf({}, '2026-11-15');

    test('a leg follows the anchor\'s learned shift (the leg after moves, the leg before does not)', () {
      // plan 08:35-13:30; one early finish of -10 min -> shift -5: anchor ends 13:25, the return leg starts 13:25
      final occ = _event({
        'id': 'o1', 'routine_id': 'r-uni', 'is_exception': true, 'status': 'done', 'title': 'x', 'kind': 'university',
        'starts_at': '2026-11-08T08:35', 'ends_at': '2026-11-08T13:30', 'actual_end_at': '2026-11-08T13:20',
      });
      final bl = resolveDay(d, routines, [occ], p, _settings({}));
      expect(_blocks(bl), [
        ['رحلة: البيت ← الجامعة', '06:35', '08:35'],
        ['الدوام الجامعي', '08:35', '13:25'],
        ['رحلة: الجامعة ← البيت', '13:25', '15:55'],
      ]);
    });

    test('a leg ignores its own days_mask / start fields and honours only active + duration_min of its override', () {
      final odd = Routine.fromJson({
        ...leg('t-back').toJson(),
        'days_mask': 2, // Tuesday only: ignored
        'start_mode': 'fixed', 'start_time': '03:00', // ignored
        'day_overrides': {'7': {'duration_min': 150, 'end_time': '23:00', 'title': 'zzz'}}, // only duration counts
      });
      final bl = resolveDay(d, [leg('r-uni'), leg('t-to'), odd], const [], p, _settings({}));
      expect(_blocks(bl).last, ['رحلة: الجامعة ← البيت', '13:30', '16:00']);
    });

    test('an inactive leg, a leg switched off for the weekday, or a deleted anchor shows nothing', () {
      final off = Routine.fromJson({...leg('t-back').toJson(), 'day_overrides': {'7': {'active': false}}});
      expect(resolveDay(d, [leg('r-uni'), off], const [], p, _settings({})).map((b) => b.title).toList(), ['الدوام الجامعي']);
      final inactive = Routine.fromJson({...leg('t-back').toJson(), 'active': false});
      expect(resolveDay(d, [leg('r-uni'), inactive], const [], p, _settings({})).length, 1);
      final deleted = Routine.fromJson({...leg('r-uni').toJson(), 'deleted_at': _stamp});
      expect(resolveDay(d, [deleted, leg('t-to'), leg('t-back')], const [], p, _settings({})), isEmpty);
    });

    test('one level only: a leg whose anchor is itself a leg is an orphan', () {
      final chained = Routine.fromJson({...leg('t-orphan').toJson(), 'anchor_routine_id': 't-to', 'anchor_side': 'before'});
      final bl = resolveDay(d, [leg('r-uni'), leg('t-to'), chained], const [], p, _settings({}));
      expect(bl.map((b) => b.title).toList(), ['رحلة: البيت ← الجامعة', 'الدوام الجامعي']);
    });

    test('legs are commute blocks: the ledger gives them margins (rule M) and keeps the invariant', () {
      final bl = resolveDay(d, routines, const [], p, _settings({}));
      final w = (start: DateTime(2026, 11, 15, 5, 10), end: DateTime(2026, 11, 15, 22, 0));
      final led = computeLedger(bl, w.start, w.end, tripMarginMin: 15, safetyMarginPct: 10, marginMinOf: (b) => routines.where((r) => r.id == b.routineId).map((r) => r.marginMin).firstOrNull);
      expect(led.balanced, true);
      expect(led.accounts['commute'], 120 + 150);
      expect(led.accounts['margin'], 15 + 15); // before the first leg (06:20-06:35) and after the last (16:00-16:15); the anchor side is a block
    });

    test('an anchor block now carries no baseline for legs (no occurrence event of a leg is built from the plan)', () {
      expect(baselineWindow(leg('t-to'), d, p), isNull);
      expect(baselineWindow(leg('r-uni'), d, p), isNotNull);
    });
  });

  group('day_rules.json (rule W + skipped)', () {
    final v = _vec('day_rules');
    final iso = v['date'] as String;
    final date = DateTime.parse(iso);
    final prayer = _prayerOf(Map<String, dynamic>.from((v['prayer_times'] as Map)[iso] as Map), iso);

    final cases = v['window_cases'] as List;
    test('the vector has seven window cases', () => expect(cases.length, 7));
    for (final c in cases) {
      test(c['name'] as String, () {
        final w = dayBounds(date, prayer, _settings(Map<String, dynamic>.from(c['settings'] as Map)));
        expect(_min(w.start, date), c['expected_start_min']);
        expect(_min(w.end, date), c['expected_end_min']); // may exceed 1440 (next day)
      });
    }

    test('skipped case: an event with status skipped is not a block', () {
      final sc = v['skipped_case'] as Map<String, dynamic>;
      final bl = resolveDay(date, const [], [for (final e in sc['events'] as List) _event(Map<String, dynamic>.from(e as Map))], prayer, _settings({}));
      expect(_blocks(bl), [for (final b in sc['expected_blocks'] as List) List<String>.from(b as List)]);
      expect(bl, isEmpty);
    });

    test('a skipped event is not in the gaps and not in the ledger either (exception or not)', () {
      final ok = _event({'id': 'e-ok', 'is_exception': false, 'status': 'planned', 'title': 'ok', 'kind': 'other', 'starts_at': '2026-11-16T10:00', 'ends_at': '2026-11-16T11:00'});
      final sk = _event({'id': 'e-sk', 'is_exception': false, 'status': 'skipped', 'title': 'x', 'kind': 'other', 'starts_at': '2026-11-16T14:00', 'ends_at': '2026-11-16T15:00'});
      final s = _settings({});
      final w = dayBounds(date, prayer, s);
      final bl = resolveDay(date, const [], [ok, sk], prayer, s);
      expect(bl.map((b) => b.title).toList(), ['ok']);
      final led = computeLedger(bl, w.start, w.end, tripMarginMin: 15, safetyMarginPct: 10);
      expect(led.accounts['other'], 60); // only the planned hour
      expect(led.balanced, true);
      expect(computeGaps(bl, w.start, w.end, 10).map((g) => g.minutes).fold<int>(0, (a, b) => a + b), 880 - 60);
    });
  });
}
