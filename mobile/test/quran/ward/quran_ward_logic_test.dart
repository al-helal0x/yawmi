// OWNER: Member 4. The pure logic of the daily ward (contracts/quran_ui.md §4).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/ward/quran_ward_logic.dart';
import 'package:yawmi/shared/models/models.dart';

const _today = '2026-12-25';
final _stamp = DateTime.utc(2026, 12, 1);

QuranSegmentRow _seg(String id, {int page = 10, int surah = 2, int from = 1, int to = 5, int halves = 2, int rating10 = 70, String on = '2026-12-01', bool isNew = false, bool deleted = false}) =>
    QuranSegmentRow(
        id: id, userId: '', createdAt: _stamp, updatedAt: _stamp, deletedAt: deleted ? _stamp : null,
        surah: surah, ayahFrom: from, ayahTo: to, page: page, halves: halves, rating10: rating10, memorizedOn: on, isNew: isNew);

QuranTestRow _test(String id, String? seg, String on, {int? errors, String? start, DateTime? at, bool deleted = false}) => QuranTestRow(
    id: id, userId: '', createdAt: _stamp, updatedAt: _stamp, deletedAt: deleted ? _stamp : null,
    segmentId: seg, testedOn: on, at: at ?? DateTime.parse('${on}T06:00:00Z'), errors: errors, start: start);

List<String> _ids(List<WardItem> items) => [for (final i in items) i.segment.id];

/// Enough pages that today's recordings could reorder the block if the list were not frozen.
List<QuranSegmentRow> _many() => [for (var p = 10; p < 30; p++) _seg('p$p', page: p, rating10: p < 15 ? 50 : 70)];

void main() {
  group('adapter', () {
    test('drops deleted rows and tests without a segment', () {
      expect(engineSegments([_seg('a'), _seg('b', deleted: true)]).map((s) => s.id), ['a']);
      final tests = engineTests([
        _test('1', 'a', '2026-12-20', errors: 0),
        _test('2', null, '2026-12-20', errors: 0),
        _test('3', 'a', '2026-12-20', errors: 0, deleted: true),
      ]);
      expect(tests.map((t) => t.id), ['1']);
      expect(tests.single.segment, 'a');
    });

    test('at is written as a UTC ISO text', () {
      final t = engineTests([_test('1', 'a', '2026-12-20', errors: 0, at: DateTime.parse('2026-12-20T09:30:00+03:00'))]).single;
      expect(t.at, '2026-12-20T06:30:00.000Z');
    });
  });

  group('the list stays put during the day', () {
    final old = [_test('old', 'p20', '2026-12-24', errors: 1)];

    test('recording a test today changes neither the lists nor the order, only the done mark', () {
      final first = buildWardDay(_many(), old, const {}, _today);
      expect(first.block, isNotEmpty);
      expect(first.prompts, isNotEmpty);
      expect(doneCount(first.block), 0);

      final target = first.block.first.segment.id;
      final prompt = first.prompts.first.segment.id;
      final after = buildWardDay(
          _many(), [...old, _test('n1', target, _today, errors: 0), _test('n2', prompt, _today, start: 'direct')], const {}, _today);

      expect(_ids(after.near), _ids(first.near));
      expect(_ids(after.block), _ids(first.block));
      expect(_ids(after.prompts), _ids(first.prompts));
      expect(after.block.first.done, isTrue);
      expect(after.prompts.first.done, isTrue);
      expect(doneCount(after.block), 1);
    });

    test('the latest test of today is the one shown', () {
      final first = buildWardDay(_many(), old, const {}, _today);
      final target = first.block.first.segment.id;
      final day = buildWardDay(_many(), [
        ...old,
        _test('late', target, _today, errors: 2, at: DateTime.utc(2026, 12, 25, 9)),
        _test('early', target, _today, errors: 7, at: DateTime.utc(2026, 12, 25, 8)),
      ], const {}, _today);
      expect(day.block.first.todayTest!.id, 'late');
    });

    test('the state of new memorisation follows ALL tests, today included', () {
      final rows = [_seg('new', page: 50, isNew: true, on: '2026-12-24'), _seg('old', page: 10)];
      expect(buildWardDay(rows, const [], const {'rest_dow': <int>[]}, _today).newAllowed, isTrue);
      final after = buildWardDay(rows, [_test('1', 'new', _today, errors: 9)], const {'rest_dow': <int>[]}, _today);
      expect(after.newAllowed, isFalse);
      expect(after.newPausedReason, 'stabilize_new');
      expect(_ids(after.near), ['new']);
    });

    test('no segments', () {
      final day = buildWardDay(const [], const [], const {}, _today);
      expect(day.hasSegments, isFalse);
      expect(day.isListEmpty, isTrue);
    });
  });

  group('quran_day_plan.json through the adapter', () {
    final vector = jsonDecode(File('../contracts/test_vectors/quran_day_plan.json').readAsStringSync()) as Map<String, dynamic>;
    for (final c in vector['cases'] as List) {
      final today = c['today'] as String;
      test(c['name'] as String, () {
        final segments = [
          for (final s in c['segments'] as List)
            _seg(s['id'] as String,
                page: s['page'] as int, surah: s['surah'] as int, from: s['ayah_from'] as int, to: s['ayah_from'] as int,
                halves: s['halves'] as int, rating10: s['rating10'] as int, on: s['memorized_on'] as String, isNew: s['is_new'] == true),
        ];
        final tests = [
          for (final t in c['tests'] as List)
            QuranTestRow(
                id: t['id'] as String, userId: '', createdAt: _stamp, updatedAt: _stamp,
                segmentId: t['segment'] as String, testedOn: t['tested_on'] as String, at: DateTime.parse(t['at'] as String).toUtc(),
                errors: t['errors'] as int?, start: t['start'] as String?, other: t['other'] == true),
        ];
        final day = buildWardDay(segments, tests, Map<String, dynamic>.from((c['settings'] as Map?) ?? const {}), today);
        final expected = c['expected'] as Map<String, dynamic>;

        expect(day.newAllowed, expected['new_allowed']);
        expect(day.newPausedReason, expected['new_paused_reason']);
        // the vector plans over all tests; the lists match it when nothing was recorded today
        if (tests.every((t) => t.testedOn != today)) {
          expect(_ids(day.near), expected['near']);
          expect(_ids(day.block), expected['block']);
          expect(_ids(day.prompts), expected['prompts']);
          expect(day.assess, expected['mode'] == 'assess');
        }
      });
    }
  });

  group('recording', () {
    final segment = _seg('a', from: 6, to: 16);
    final now = DateTime(2026, 12, 25, 21, 15, 3, 7, 9);

    test('one tap zero', () {
      final row = buildTestRow(segment: segment, now: now, errors: 0, errorAyat: [7]);
      expect(row.segmentId, 'a');
      expect(row.testedOn, '2026-12-25');
      expect(row.errors, 0);
      expect(row.start, isNull);
      expect(row.errorAyat, isEmpty);
      expect(row.at.isUtc, isTrue);
      expect(row.at.microsecond, 0);
      expect(row.at.millisecondsSinceEpoch, now.millisecondsSinceEpoch);
    });

    test('keeps only the ayahs of the segment, sorted and unique', () {
      final row = buildTestRow(segment: segment, now: now, errors: 3, other: true, errorAyat: [12, 6, 99, 12, 1]);
      expect(row.errorAyat, [6, 12]);
      expect(row.other, isTrue);
    });

    test('each recording is a new row', () {
      final a = buildTestRow(segment: segment, now: now, start: 'cued');
      final b = buildTestRow(segment: segment, now: now, start: 'cued');
      expect(a.id, isNot(b.id));
    });

    test('rejects impossible input', () {
      expect(() => buildTestRow(segment: segment, now: now), throwsArgumentError);
      expect(() => buildTestRow(segment: segment, now: now, errors: 100), throwsArgumentError);
      expect(() => buildTestRow(segment: segment, now: now, errors: -1), throwsArgumentError);
      expect(() => buildTestRow(segment: segment, now: now, start: 'maybe'), throwsArgumentError);
    });

    test('typed error counts', () {
      expect(parseErrorCount('0'), 0);
      expect(parseErrorCount(' 98 '), 98);
      expect(parseErrorCount('١٢'), 12);
      expect(parseErrorCount('۳'), 3);
      for (final bad in ['', '99', '-1', '1.5', 'x', '1000000000000000000000']) {
        expect(parseErrorCount(bad), isNull, reason: bad);
      }
    });

    test('segment ayahs and surah names', () {
      expect(segmentAyat(_seg('a', from: 3, to: 5)), [3, 4, 5]);
      expect(surahName(1), 'الفاتحة');
      expect(surahName(115), '115');
    });
  });
}
