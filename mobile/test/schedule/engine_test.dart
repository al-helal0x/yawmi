// OWNER: Member 4. Engine tests: contracts/test_vectors/free_gaps.json + edge cases (same cases as the web engine).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/compute_gaps.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-01-01T00:00:00Z';

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Routine _routine(Map<String, dynamic> j) => Routine.fromJson({
      'created_at': _stamp,
      'updated_at': _stamp,
      ...j,
    });

PrayerDay _prayer(String date, Map<String, dynamic> p) => PrayerDay.fromJson({
      'id': 'p-$date',
      'created_at': _stamp,
      'updated_at': _stamp,
      'date': date,
      'latitude': 0,
      'longitude': 0,
      'method': 3,
      ...p,
    });

UserSettings _settings({int margin = 10, int bedtime = 90}) => UserSettings.fromJson({
      'id': 's1',
      'created_at': _stamp,
      'updated_at': _stamp,
      'safety_margin_pct': margin,
      'bedtime_after_isha_min': bedtime,
    });

CalEvent _event(String id, String date, String from, String to,
        {String? routineId, bool exception = false, String status = 'planned', String kind = 'other'}) =>
    CalEvent.fromJson({
      'id': id,
      'created_at': _stamp,
      'updated_at': _stamp,
      'title': 'ev-$id',
      'kind': kind,
      'starts_at': DateTime.parse('${date}T$from:00').toUtc().toIso8601String(),
      'ends_at': DateTime.parse('${date}T$to:00').toUtc().toIso8601String(),
      'status': status,
      'routine_id': routineId,
      'is_exception': exception,
    });

ResolvedBlock _blk(DateTime d, String from, String to, {BlockKind kind = BlockKind.other}) {
  final iso = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  return ResolvedBlock(
    title: 'b',
    kind: kind,
    start: DateTime.parse('${iso}T$from:00'),
    end: DateTime.parse('${iso}T$to:00'),
  );
}

void main() {
  final vector = jsonDecode(File('../contracts/test_vectors/free_gaps.json').readAsStringSync()) as Map<String, dynamic>;
  final dateIso = vector['date'] as String;
  final date = DateTime.parse(dateIso);

  final prayerJson = Map<String, dynamic>.from(vector['prayer'] as Map);
  final prayer = _prayer(dateIso, prayerJson);
  final st = vector['settings'] as Map<String, dynamic>;
  final settings = _settings(margin: st['safety_margin_pct'] as int, bedtime: st['bedtime_after_isha_min'] as int);
  final routines = [
    for (final r in vector['routines'] as List) _routine({'user_id': 'u', ...(r as Map<String, dynamic>)}),
  ];

  group('free_gaps.json (Sunday example)', () {
    test('resolveDay matches expected_blocks', () {
      final blocks = resolveDay(date, routines, const [], prayer, settings);
      final expected = vector['expected_blocks'] as List;
      expect(blocks.length, expected.length);
      for (var i = 0; i < expected.length; i++) {
        final e = expected[i] as Map<String, dynamic>;
        expect(blocks[i].title, e['title']);
        expect(_hhmm(blocks[i].start), e['start']);
        expect(_hhmm(blocks[i].end), e['end']);
      }
    });

    test('computeGaps matches expected_gaps (both gaps asserted)', () {
      final blocks = resolveDay(date, routines, const [], prayer, settings);
      final b = dayBounds(date, prayer, settings);
      expect(_hhmm(b.start), '05:10');
      expect(_hhmm(b.end), '19:50');
      final gaps = computeGaps(blocks, b.start, b.end, settings.safetyMarginPct);
      final expected = vector['expected_gaps'] as List;
      expect(gaps.length, expected.length);
      for (var i = 0; i < expected.length; i++) {
        final e = expected[i] as Map<String, dynamic>;
        expect(_hhmm(gaps[i].start), e['start']);
        expect(_hhmm(gaps[i].end), e['end']);
        expect(gaps[i].minutes, e['minutes']);
        expect(gaps[i].usableMinutes, e['usableMinutes']);
      }
    });

    test('commute blocks are surfaced as investable, not as free gaps', () {
      final blocks = resolveDay(date, routines, const [], prayer, settings);
      final c = investableCommutes(blocks);
      expect(c.length, 2);
      expect(c.first.companionGoalId, 'g1');
    });
  });

  group('resolveDay edge cases', () {
    test('ignores other weekdays, inactive and deleted routines', () {
      final rs = [
        _routine({'id': 'a', 'title': 'a', 'day_of_week': 7, 'start_mode': 'fixed', 'start_time': '08:00', 'end_mode': 'duration', 'duration_min': 30}),
        _routine({'id': 'b', 'title': 'b', 'day_of_week': 1, 'start_mode': 'fixed', 'start_time': '08:00', 'end_mode': 'duration', 'duration_min': 30}),
        _routine({'id': 'c', 'title': 'c', 'day_of_week': 7, 'active': false, 'start_mode': 'fixed', 'start_time': '09:00', 'end_mode': 'duration', 'duration_min': 30}),
        _routine({'id': 'd', 'title': 'd', 'day_of_week': 7, 'deleted_at': _stamp, 'start_mode': 'fixed', 'start_time': '10:00', 'end_mode': 'duration', 'duration_min': 30}),
      ];
      final blocks = resolveDay(date, rs, const [], prayer, settings);
      expect(blocks.map((b) => b.title).toList(), ['a']);
    });

    test('after_previous with no previous block is ignored (and the chain stays valid)', () {
      final rs = [
        _routine({'id': 'a', 'title': 'a', 'day_of_week': 7, 'sort_order': 1, 'start_mode': 'after_previous', 'end_mode': 'duration', 'duration_min': 30}),
        _routine({'id': 'b', 'title': 'b', 'day_of_week': 7, 'sort_order': 2, 'start_mode': 'fixed', 'start_time': '08:00', 'end_mode': 'duration', 'duration_min': 30}),
        _routine({'id': 'c', 'title': 'c', 'day_of_week': 7, 'sort_order': 3, 'start_mode': 'after_previous', 'end_mode': 'duration', 'duration_min': 15}),
      ];
      final blocks = resolveDay(date, rs, const [], prayer, settings);
      expect(blocks.map((b) => b.title).toList(), ['b', 'c']);
      expect(_hhmm(blocks[1].start), '08:30');
      expect(_hhmm(blocks[1].end), '08:45');
    });

    test('end <= start crosses midnight', () {
      final rs = [
        _routine({'id': 'a', 'title': 'late', 'day_of_week': 7, 'start_mode': 'fixed', 'start_time': '23:00', 'end_mode': 'fixed', 'end_time': '01:00'}),
      ];
      final blocks = resolveDay(date, rs, const [], prayer, settings);
      expect(blocks.single.end.difference(blocks.single.start).inMinutes, 120);
      expect(blocks.single.end.day, date.day + 1);
    });

    test('prayer_relative start and end with negative offset', () {
      final rs = [
        _routine({
          'id': 'a', 'title': 'p', 'day_of_week': 7,
          'start_mode': 'prayer_relative', 'start_prayer': 'dhuhr', 'start_offset_min': -10,
          'end_mode': 'prayer_relative', 'end_prayer': 'asr', 'end_offset_min': -30,
        }),
      ];
      final blocks = resolveDay(date, rs, const [], prayer, settings);
      expect(_hhmm(blocks.single.start), '11:30');
      expect(_hhmm(blocks.single.end), '14:00');
    });

    test('invalid data (missing time / bad format) drops the block instead of throwing', () {
      final rs = [
        _routine({'id': 'a', 'title': 'x', 'day_of_week': 7, 'start_mode': 'fixed', 'end_mode': 'duration', 'duration_min': 10}),
        _routine({'id': 'b', 'title': 'y', 'day_of_week': 7, 'start_mode': 'fixed', 'start_time': 'oops', 'end_mode': 'duration', 'duration_min': 10}),
        _routine({'id': 'c', 'title': 'ok', 'day_of_week': 7, 'start_mode': 'fixed', 'start_time': '12:00', 'end_mode': 'duration', 'duration_min': 10}),
      ];
      final blocks = resolveDay(date, rs, const [], prayer, settings);
      expect(blocks.map((b) => b.title).toList(), ['ok']);
    });

    test('routines are ordered by sort_order and the result by start', () {
      final rs = [
        _routine({'id': 'a', 'title': 'second', 'day_of_week': 7, 'sort_order': 2, 'start_mode': 'fixed', 'start_time': '09:00', 'end_mode': 'duration', 'duration_min': 30}),
        _routine({'id': 'b', 'title': 'first', 'day_of_week': 7, 'sort_order': 1, 'start_mode': 'fixed', 'start_time': '07:00', 'end_mode': 'duration', 'duration_min': 30}),
      ];
      final blocks = resolveDay(date, rs, const [], prayer, settings);
      expect(blocks.map((b) => b.title).toList(), ['first', 'second']);
    });

    test('exception event replaces its routine block; skipped exception only hides it', () {
      final rs = [
        _routine({'id': 'r1', 'title': 'class', 'kind': 'university', 'day_of_week': 7, 'start_mode': 'fixed', 'start_time': '08:00', 'end_mode': 'fixed', 'end_time': '10:00'}),
        _routine({'id': 'r2', 'title': 'next', 'day_of_week': 7, 'sort_order': 1, 'start_mode': 'after_previous', 'end_mode': 'duration', 'duration_min': 30}),
      ];
      final moved = _event('e1', dateIso, '09:00', '11:00', routineId: 'r1', exception: true);
      var blocks = resolveDay(date, rs, [moved], prayer, settings);
      expect(blocks.map((b) => b.title).toList(), ['ev-e1', 'next']);
      expect(_hhmm(blocks[1].start), '10:00'); // chain unaffected by the exception

      final skipped = _event('e2', dateIso, '08:00', '10:00', routineId: 'r1', exception: true, status: 'skipped');
      blocks = resolveDay(date, rs, [skipped], prayer, settings);
      expect(blocks.map((b) => b.title).toList(), ['next']);
    });

    test('events: only that day, not deleted; plain events are added as is', () {
      final rs = <Routine>[];
      final other = _event('e1', '2026-11-16', '09:00', '10:00');
      final deleted = CalEvent.fromJson({..._event('e2', dateIso, '09:00', '10:00').toJson(), 'deleted_at': _stamp});
      final ok = _event('e3', dateIso, '09:00', '10:00');
      final blocks = resolveDay(date, rs, [other, deleted, ok], prayer, settings);
      expect(blocks.map((b) => b.title).toList(), ['ev-e3']);
    });
  });

  group('computeGaps edge cases', () {
    final d = DateTime(2026, 11, 15);
    final start = DateTime(2026, 11, 15, 8);
    final end = DateTime(2026, 11, 15, 12);

    test('no blocks => one gap for the whole window', () {
      final g = computeGaps(const [], start, end, 10);
      expect(g.length, 1);
      expect(g.single.minutes, 240);
      expect(g.single.usableMinutes, 216);
    });

    test('overlapping and contained blocks are merged', () {
      final g = computeGaps([_blk(d, '09:00', '10:30'), _blk(d, '10:00', '11:00'), _blk(d, '09:30', '09:45')], start, end, 0);
      expect(g.map((x) => [_hhmm(x.start), _hhmm(x.end)]).toList(), [['08:00', '09:00'], ['11:00', '12:00']]);
    });

    test('blocks are clipped to the window; fully covered day => no gaps', () {
      expect(computeGaps([_blk(d, '07:00', '13:00')], start, end, 10), isEmpty);
      final g = computeGaps([_blk(d, '07:00', '09:00')], start, end, 0);
      expect(g.single.minutes, 180);
    });

    test('gaps shorter than minGapMin are ignored; exactly minGapMin is kept', () {
      final g = computeGaps([_blk(d, '08:10', '11:45')], start, end, 0);
      expect(g.length, 1); // 08:00-08:10 (10m) dropped, 11:45-12:00 (15m) kept
      expect(g.single.minutes, 15);
      final g2 = computeGaps([_blk(d, '08:10', '11:45')], start, end, 0, minGapMin: 20);
      expect(g2, isEmpty);
    });

    test('usableMinutes uses floor', () {
      final g = computeGaps([_blk(d, '08:00', '11:17')], start, end, 10); // 43 min
      expect(g.single.minutes, 43);
      expect(g.single.usableMinutes, 38); // floor(43 * 0.9) = 38
    });

    test('sleep and commute blocks are not free gaps', () {
      final g = computeGaps([_blk(d, '08:00', '10:00', kind: BlockKind.sleep), _blk(d, '10:00', '11:00', kind: BlockKind.commute)], start, end, 0);
      expect(g.single.minutes, 60);
    });

    test('empty / inverted window returns nothing', () {
      expect(computeGaps(const [], end, start, 10), isEmpty);
    });
  });
}
