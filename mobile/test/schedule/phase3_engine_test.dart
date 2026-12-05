// OWNER: Member 4. Phase 3 engine against the four shared vectors (the judge):
// routine_multiday, monday_full_day, routine_learning, sleep_anchor — same inputs/outputs as tools/phase3_reference.py.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/compute_gaps.dart';
import 'package:yawmi/features/schedule/engine/ledger.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/features/schedule/engine/sleep_targets.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-01-01T00:00:00Z';

Map<String, dynamic> _vec(String name) => jsonDecode(File('../contracts/test_vectors/$name.json').readAsStringSync()) as Map<String, dynamic>;

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String _utc(String local) => DateTime.parse(local).toUtc().toIso8601String(); // vector times are local naive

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

/// Vectors list only the prayers they need; the rest get plausible fillers.
PrayerDay _prayerOf(Map<String, dynamic> times, String date) => PrayerDay.fromJson({
      'id': 'p-$date',
      'created_at': _stamp,
      'updated_at': _stamp,
      'date': date,
      'latitude': 0,
      'longitude': 0,
      'method': 3,
      'fajr': '05:10',
      'sunrise': '06:30',
      'dhuhr': '11:40',
      'asr': '14:30',
      'maghrib': '16:55',
      'isha': '18:20',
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

List<List<String>> _expectedBlocks(List<dynamic> raw) => [for (final b in raw) List<String>.from(b as List)];

void main() {
  group('routine_multiday.json (rule R)', () {
    final v = _vec('routine_multiday');
    final routines = [for (final r in v['routines'] as List) _routine(r as Map<String, dynamic>)];
    final events = [for (final e in v['events'] as List) _event(e as Map<String, dynamic>)];
    final times = v['prayer_times'] as Map<String, dynamic>;
    final settings = _settings({});

    for (final c in v['cases'] as List) {
      final date = c['date'] as String;
      test('$date (ISO weekday ${c['iso_dow']})', () {
        final d = DateTime.parse(date);
        expect(isoDowOf(d), c['iso_dow']);
        final bl = resolveDay(d, routines, events, _prayerOf(Map<String, dynamic>.from(times[date] as Map), date), settings);
        expect(_blocks(bl), _expectedBlocks(c['expected_blocks'] as List));
      });
    }

    test('days_mask bits: Mon=1 .. Sun=64; null/0 uses day_of_week; override active:false switches a day off', () {
      final r = routines.firstWhere((x) => x.id == 'r-uni'); // mask 65 = Mon + Sun
      expect([for (var d = 1; d <= 7; d++) routineApplies(r, d)], [true, false, false, false, false, false, true]);
      final legacy = routines.firstWhere((x) => x.id == 'r-acc'); // day_of_week 6, no mask
      expect([for (var d = 1; d <= 7; d++) routineApplies(legacy, d)], [false, false, false, false, false, true, false]);
      final everyday = routines.firstWhere((x) => x.id == 'r-read'); // 127 but Friday off
      expect([for (var d = 1; d <= 7; d++) routineApplies(everyday, d)], [true, true, true, true, false, true, true]);
      expect(routineApplies(Routine.fromJson({...legacy.toJson(), 'days_mask': 0}), 6), true); // 0 = legacy
    });

    test('effective fields = routine merged with the weekday override (active is not merged)', () {
      final r = routines.firstWhere((x) => x.id == 'r-uni');
      expect(effectiveRoutine(r, 1).endTime, '14:45');
      expect(effectiveRoutine(r, 7).endTime, '13:30');
      expect(effectiveRoutine(r, 1).startTime, '08:35');
    });
  });

  group('monday_full_day.json (rules M + A)', () {
    final v = _vec('monday_full_day');
    final date = DateTime.parse(v['date'] as String);
    final iso = v['date'] as String;
    final settings = _settings(Map<String, dynamic>.from(v['settings'] as Map));
    final routines = [for (final r in v['routines'] as List) _routine(r as Map<String, dynamic>)];
    final prayer = _prayerOf(Map<String, dynamic>.from((v['prayer_times'] as Map)[iso] as Map), iso);
    final blocks = resolveDay(date, routines, const [], prayer, settings);

    test('blocks', () => expect(_blocks(blocks), _expectedBlocks(v['expected_blocks'] as List)));

    test('window = wake (fajr+0) .. target_bedtime', () {
      final w = dayBounds(date, prayer, settings);
      expect([_hhmm(w.start), _hhmm(w.end)], List<String>.from(v['window'] as List));
    });

    final w = dayBounds(date, prayer, settings);
    final led = computeLedger(
      blocks,
      w.start,
      w.end,
      tripMarginMin: settings.tripMarginMin,
      safetyMarginPct: settings.safetyMarginPct,
      marginMinOf: (b) => routines.where((r) => r.id == b.routineId).map((r) => r.marginMin).firstOrNull,
    );
    final exp = v['expected_ledger'] as Map<String, dynamic>;

    test('ledger accounts, free, crumbs, window', () {
      expect(led.accounts, Map<String, int>.from(exp['accounts'] as Map));
      expect(led.freeMin, exp['free_min']);
      expect(led.crumbsMin, exp['crumbs_min']);
      expect(led.windowMin, exp['window_min']);
    });

    test('invariant: sum(accounts) + free + crumbs = window', () {
      expect(led.balanced, true);
      expect(led.accountsMin + led.freeMin + led.crumbsMin, led.windowMin);
    });

    test('free gaps (15+ min) with usable_min = floor(minutes * 0.9)', () {
      final exp = v['expected_gaps'] as List;
      expect(led.gaps.length, exp.length);
      for (var i = 0; i < exp.length; i++) {
        final e = exp[i] as Map<String, dynamic>;
        expect(_hhmm(led.gaps[i].start), e['start']);
        expect(_hhmm(led.gaps[i].end), e['end']);
        expect(led.gaps[i].minutes, e['minutes']);
        expect(led.gaps[i].usableMinutes, e['usable_min']);
      }
    });

    test('a per-routine margin_min overrides the settings margin; margins never exceed the window', () {
      final bigger = computeLedger(blocks, w.start, w.end, tripMarginMin: 15, safetyMarginPct: 10, marginMinOf: (b) => 0);
      expect(bigger.accounts.containsKey('margin'), false);
      expect(bigger.balanced, true);
      final edge = computeLedger(blocks, w.start, w.end, tripMarginMin: 600, safetyMarginPct: 10);
      expect(edge.balanced, true);
    });
  });

  group('routine_learning.json (rule L)', () {
    final v = _vec('routine_learning');

    for (final c in v['shift_cases'] as List) {
      test(c['name'] as String, () => expect(learnedShift(List<int>.from(c['deviations'] as List)), c['expected_shift_min']));
    }

    test('round half UP with integer math (no round()): -2.5 -> -2, +2.5 -> 3, -3.5 -> -3', () {
      expect(learnedShift([-5]), -2);
      expect(learnedShift([5]), 3);
      expect(learnedShift([-7]), -3);
    });

    final fe = v['from_events'] as Map<String, dynamic>;
    final routine = _routine(Map<String, dynamic>.from(fe['routine'] as Map));
    final times = fe['prayer_times'] as Map<String, dynamic>;
    for (final c in fe['cases'] as List) {
      test('from events: ${c['name']}', () {
        final events = [for (final e in c['events'] as List) _event(Map<String, dynamic>.from(e as Map))];
        final date = c['date'] as String;
        final bl = resolveDay(DateTime.parse(date), [routine], events, _prayerOf(Map<String, dynamic>.from(times[date] as Map), date), _settings({}));
        expect(bl.isEmpty ? null : _hhmm(bl.first.end), c['expected_end']);
      });
    }

    test('learning key is (routine, weekday); learn=false and |dev|>90 and tiny results are ignored', () {
      final ev = [for (final e in (fe['cases'] as List)[2]['events'] as List) _event(Map<String, dynamic>.from(e as Map))];
      expect(learnedShiftFor(routine, 1, ev), -3);
      expect(learnedShiftFor(routine, 2, ev), 0);
      expect(learnedShiftFor(Routine.fromJson({...routine.toJson(), 'learn': false}), 1, ev), 0);
      expect(occurrenceDeviations('h1', 1, ev), [-10, 0]);
      // plan 19:30-19:35 (5 min) + shift -3 would end 2 min after the start (< 5): not applied
      final short = Routine.fromJson({...routine.toJson(), 'end_time': '19:35'});
      final bl = resolveDay(DateTime(2026, 11, 16), [short], ev, _prayerOf({}, '2026-11-16'), _settings({}));
      expect(_hhmm(bl.single.end), '19:35');
    });

    test('baselineWindow ignores learning (what an occurrence event stores)', () {
      final ev = [for (final e in (fe['cases'] as List)[2]['events'] as List) _event(Map<String, dynamic>.from(e as Map))];
      final d = DateTime(2026, 11, 16);
      final w = baselineWindow(routine, d, _prayerOf({}, '2026-11-16'))!;
      expect([_hhmm(w.start), _hhmm(w.end)], ['19:30', '20:10']);
      expect(_hhmm(resolveDay(d, [routine], ev, _prayerOf({}, '2026-11-16'), _settings({})).single.end), '20:07');
    });
  });

  group('sleep_anchor.json (rule S)', () {
    final v = _vec('sleep_anchor');
    final times = v['prayer_times'] as Map<String, dynamic>;
    PrayerDay? prayerFor(DateTime d) {
      final iso = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      final t = times[iso];
      return t == null ? null : _prayerOf(Map<String, dynamic>.from(t as Map), iso);
    }

    List<Map<String, dynamic>> run(String settingsKey) {
      final s = _settings(Map<String, dynamic>.from(v[settingsKey] as Map));
      return [
        for (final l in v['logs'] as List)
          () {
            final c = nightCheck(
              nightDate: DateTime.parse(l['night_date'] as String),
              sleepStart: DateTime.parse(l['sleep_start'] as String),
              sleepEnd: DateTime.parse(l['sleep_end'] as String),
              settings: s,
              prayerFor: prayerFor,
            );
            return {'night_date': c.nightDate, 'bedtime_dev_min': c.bedtimeDevMin, 'bedtime_met': c.bedtimeMet, 'wake_dev_min': c.wakeDevMin, 'wake_met': c.wakeMet};
          }(),
      ];
    }

    test('anchored (isha+90, fajr+0): the targets move with each night\'s prayer times', () {
      expect(run('settings_anchored'), [for (final e in v['expected_anchored'] as List) Map<String, dynamic>.from(e as Map)]);
    });

    test('fixed targets: unchanged rule', () {
      expect(run('settings_fixed'), [for (final e in v['expected_fixed'] as List) Map<String, dynamic>.from(e as Map)]);
    });

    test('the day window and the bedtime reminder use the same anchored targets', () {
      final s = _settings(Map<String, dynamic>.from(v['settings_anchored'] as Map));
      final p = prayerFor(DateTime(2026, 11, 15))!;
      final w = dayBounds(DateTime(2026, 11, 15), p, s);
      expect(_hhmm(w.start), '05:10'); // fajr + 0
      expect(_hhmm(w.end), '19:50'); // isha 18:20 + 90
      expect(bedtimeTargetOn(DateTime(2026, 11, 15), s, p), DateTime(2026, 11, 15, 19, 50));
      expect(bedtimeTargetOn(DateTime(2026, 11, 15), s, null), isNull); // anchored needs the prayer times
      expect(hasBedtimeTarget(s), true);
    });

    test('no targets at all => null deviations', () {
      final c = nightCheck(
        nightDate: DateTime(2026, 11, 15),
        sleepStart: DateTime(2026, 11, 15, 23),
        sleepEnd: DateTime(2026, 11, 16, 6),
        settings: _settings({}),
        prayerFor: prayerFor,
      );
      expect(c.bedtimeDevMin, isNull);
      expect(c.wakeMet, isNull);
    });
  });
}

int isoDowOf(DateTime d) => d.weekday;
