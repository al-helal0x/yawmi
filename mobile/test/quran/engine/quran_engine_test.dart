// OWNER: Member 4. The memorisation engine against quran_memory.json and quran_day_plan.json: EVERY case, plus edges.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/engine/quran_engine.dart';

Map<String, dynamic> _vector(String name) => jsonDecode(File('../contracts/test_vectors/$name').readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> _list(Object? o) => [for (final x in o as List) Map<String, dynamic>.from(x as Map)];

List<QuranSegment> _segments(Object? o) => [for (final j in _list(o)) QuranSegment.fromJson(j)];

List<QuranTest> _tests(Object? o) => [for (final j in _list(o)) QuranTest.fromJson(j)];

QuranSegment _seg(String id, {int page = 10, int rating10 = 70, String on = '2026-12-01', int halves = 2, bool isNew = false, int surah = 4, int ayah = 1}) =>
    QuranSegment(id: id, surah: surah, page: page, ayahFrom: ayah, halves: halves, rating10: rating10, memorizedOn: on, isNew: isNew);

QuranTest _test(String id, String seg, String on, {int? errors, String? start, bool other = false}) =>
    QuranTest(id: id, segment: seg, testedOn: on, at: '${on}T06:00:00Z', errors: errors, start: start, other: other);

void main() {
  group('quran_memory.json: segmentState', () {
    final cases = _list(_vector('quran_memory.json')['cases']);
    test('the vector has the cases of the contract', () => expect(cases.length, greaterThanOrEqualTo(11)));
    for (final c in cases) {
      test(c['name'] as String, () {
        final got = segmentState(QuranSegment.fromJson(Map<String, dynamic>.from(c['segment'] as Map)), _tests(c['tests']), c['today'] as String, const QuranSettings());
        expect(got.toJson(), c['expected']);
      });
    }
  });

  group('quran_day_plan.json: planDay', () {
    final doc = _vector('quran_day_plan.json');
    test('the defaults are the contract ones', () => expect(const QuranSettings().toJson(), doc['defaults']));
    test('an empty or missing settings object means the defaults', () {
      expect(QuranSettings.fromJson(null).toJson(), doc['defaults']);
      expect(QuranSettings.fromJson(const {}).toJson(), doc['defaults']);
    });
    for (final c in _list(doc['cases'])) {
      test(c['name'] as String, () {
        final settings = c['settings'] == null ? null : QuranSettings.fromJson(Map<String, dynamic>.from(c['settings'] as Map));
        final got = planDay(_segments(c['segments']), _tests(c['tests']), c['today'] as String, settings);
        expect(got.toJson(), c['expected']);
      });
    }
  });

  group('the rules, one by one', () {
    test('initialS10 from the first rating', () {
      final want = {0: 30, 54: 30, 55: 60, 69: 60, 70: 100, 74: 100, 75: 140, 79: 140, 80: 210, 84: 210, 85: 300, 89: 300, 90: 450, 100: 450};
      for (final e in want.entries) {
        expect(initialS10(e.key), e.value, reason: '${e.key}');
      }
    });

    test('retrievability: 900 at s10 days, half up, and a negative age counts as 0', () {
      expect(retrievability(300, 0), 1000);
      expect(retrievability(300, 30), 900); // s10 = 300 tenths = 30 days -> 90%
      expect(retrievability(300, -5), 1000);
      expect(retrievability(10, 1), 900); // 9000*10 / (9*10 + 10*1)
    });

    test('gradeErrors converts to a full page first', () {
      const c = QuranSettings();
      expect(gradeErrors(0, 2, c), QuranGrade.fluent);
      expect(gradeErrors(1, 2, c), QuranGrade.minor);
      expect(gradeErrors(2, 2, c), QuranGrade.minor);
      expect(gradeErrors(3, 2, c), QuranGrade.struggled);
      expect(gradeErrors(5, 2, c), QuranGrade.struggled);
      expect(gradeErrors(6, 2, c), QuranGrade.forgot);
      // half a page: every error counts double
      expect(gradeErrors(1, 1, c), QuranGrade.minor);
      expect(gradeErrors(2, 1, c), QuranGrade.struggled);
      expect(gradeErrors(3, 1, c), QuranGrade.forgot);
      expect(gradeErrors(99, 1, c), QuranGrade.forgot);
    });

    test('nextS10: the growth caps, the lapse, the helper, the bounds', () {
      expect(nextS10(300, QuranGrade.fluent, 1000), 300); // no gap, no growth
      expect(nextS10(300, QuranGrade.fluent, 0), 750); // inc capped at 1500: 300 * 2.5
      expect(nextS10(300, QuranGrade.minor, 0), 450); // inc capped at 500
      expect(nextS10(300, QuranGrade.struggled, 500), 300);
      expect(nextS10(300, QuranGrade.forgot, 500), 120); // -600
      expect(nextS10(300, QuranGrade.fluent, 0, other: true), 840); // 1500 * 1.2 = 1800 -> 300 * 2.8
      expect(nextS10(300, QuranGrade.forgot, 500, other: true), 120); // the helper only multiplies a positive growth
      expect(nextS10(20, QuranGrade.forgot, 500), kS10Min);
      expect(nextS10(1700, QuranGrade.fluent, 0), kS10Max);
    });
  });

  group('edges of the log', () {
    const cfg = QuranSettings();

    test('a test after "today" is ignored', () {
      final g = _seg('a', rating10: 85);
      final base = segmentState(g, const [], '2027-01-10', cfg);
      final future = segmentState(g, [_test('1', 'a', '2027-01-11', errors: 9)], '2027-01-10', cfg);
      expect(future.toJson(), base.toJson());
    });

    test('tests of another segment are ignored', () {
      final g = _seg('a');
      expect(segmentState(g, [_test('1', 'b', '2026-12-05', errors: 0)], '2026-12-10', cfg).passDays, 0);
    });

    test('the order of the log does not matter, only (tested_on, at, id)', () {
      final g = _seg('a', rating10: 85);
      final t1 = _test('2', 'a', '2027-01-10', errors: 0);
      final t2 = _test('1', 'a', '2026-12-20', errors: 9);
      expect(segmentState(g, [t1, t2], '2027-01-10', cfg).toJson(), segmentState(g, [t2, t1], '2027-01-10', cfg).toJson());
    });

    test('two tests of the same day are replayed by `at` then `id`', () {
      final g = _seg('a', rating10: 85);
      const early = QuranTest(id: 'z', segment: 'a', testedOn: '2026-12-20', at: '2026-12-20T06:00:00Z', errors: 9);
      const late = QuranTest(id: 'a', segment: 'a', testedOn: '2026-12-20', at: '2026-12-20T18:00:00Z', errors: 0);
      final s = segmentState(g, [late, early], '2026-12-21', cfg);
      expect(s.failing, false); // the later one (fluent) is the last result
      expect(s.retryCont, false);
    });

    test('a stumble makes the segment due from the NEXT day, not the same day', () {
      final g = _seg('a', rating10: 85);
      final t = [_test('1', 'a', '2026-12-20', errors: 4)];
      expect(segmentState(g, t, '2026-12-20', cfg).retryCont, false);
      expect(segmentState(g, t, '2026-12-21', cfg).retryCont, true);
      // ...until a good result comes
      final fixed = [...t, _test('2', 'a', '2026-12-22', errors: 0)];
      expect(segmentState(g, fixed, '2026-12-23', cfg).retryCont, false);
    });

    test('the beginning is graded on its own: cued = stumble, none = lapse, direct = fluent', () {
      final g = _seg('a', rating10: 85);
      Map<String, dynamic> j(String s) => segmentState(g, [_test('1', 'a', '2026-12-20', start: s)], '2026-12-25', cfg).toJson();
      expect(j('cued')['retry_start'], true);
      expect(j('cued')['s10_cont'], 300); // the continuation is untouched
      expect(j('none')['s10_start'], 120);
      expect(j('direct')['retry_start'], false);
      expect(j('direct')['failing'], false);
    });

    test('a test with errors AND start updates both indicators', () {
      final g = _seg('a', rating10: 85);
      final s = segmentState(g, [_test('1', 'a', '2027-01-10', errors: 0, start: 'none')], '2027-01-10', cfg);
      expect(s.s10Cont > 300, true);
      expect(s.s10Start < 300, true);
    });

    test('the same day repeated does not inflate the stability', () {
      final g = _seg('a', rating10: 85);
      final once = segmentState(g, [_test('1', 'a', '2026-12-05', errors: 0)], '2026-12-05', cfg);
      final thrice = segmentState(g, [for (var i = 1; i <= 3; i++) _test('$i', 'a', '2026-12-05', errors: 0)], '2026-12-05', cfg);
      expect(thrice.s10Cont, once.s10Cont);
      expect(thrice.passDays, 1);
    });
  });

  group('edges of the plan', () {
    List<QuranSegment> library() => [for (var p = 77; p <= 82; p++) _seg('n$p', page: p)];

    test('an empty library gives an empty plan that allows new memorisation', () {
      final p = planDay(const [], const [], '2026-12-23'); // a Wednesday
      expect([p.near, p.block, p.prompts, p.newAllowed, p.mode], [<String>[], <String>[], <String>[], true, 'normal']);
    });

    test('Friday is the rest day: no new part, whatever else', () {
      final p = planDay(library(), const [], '2026-12-25'); // a Friday
      expect([p.newAllowed, p.newPausedReason], [false, 'rest_day']);
    });

    test('a rest day on another weekday follows the settings', () {
      final s = QuranSettings.fromJson({
        'rest_dow': [3]
      });
      expect(planDay(library(), const [], '2026-12-23', s).newPausedReason, 'rest_day'); // a Wednesday
      expect(planDay(library(), const [], '2026-12-25', s).newPausedReason, isNot('rest_day'));
    });

    test('the plan is the same however the input lists are ordered (and the input is not changed)', () {
      final segs = library();
      final tests = [_test('1', 'n77', '2026-12-22', errors: 0), _test('2', 'n79', '2026-12-22', errors: 4)];
      final a = planDay(segs, tests, '2026-12-23').toJson();
      final b = planDay(segs.reversed.toList(), tests.reversed.toList(), '2026-12-23').toJson();
      expect(b, a);
      expect(segs.first.id, 'n77');
    });

    test('the same day always gives the same random prompts; another day another order', () {
      final segs = [for (var p = 100; p < 140; p++) _seg('s$p', page: p, rating10: 60)];
      final a = planDay(segs, const [], '2026-12-23').prompts;
      expect(planDay(segs, const [], '2026-12-23').prompts, a);
      expect(planDay(segs, const [], '2026-12-24').prompts == a, false);
      expect(a.length, 3);
    });

    test('a block never leaves the page chain: a gap of more than one page stops it', () {
      final segs = [_seg('a', page: 10, rating10: 50), _seg('b', page: 11, rating10: 90), _seg('c', page: 14, rating10: 90)];
      final p = planDay(segs, const [], '2026-12-23');
      expect(p.block, ['a', 'b']);
    });

    test('a segment with halves=1 costs one half page of the budget', () {
      final segs = [for (var i = 0; i < 12; i++) _seg('h$i', page: 20 + i, halves: 1, rating10: 70)];
      final p = planDay(segs, const [], '2026-12-23');
      // far budget: far_min 12 min = 12*120/120 = 12 half pages, 70% = 8.4 -> 8 half pages
      expect(p.block.length, 8);
    });

    test('a new part is listed first and never exceeds the near budget', () {
      final segs = [...library(), for (var i = 0; i < 12; i++) _seg('w$i', page: 200 + i, halves: 1, isNew: true, on: '2026-12-22')];
      final p = planDay(segs, const [], '2026-12-23');
      expect(p.near.length, 8); // near_min 8 min = 8 half pages
    });

    test('a segment memorised in the future is never near', () {
      final segs = [_seg('f', page: 5, isNew: true, on: '2027-02-01')];
      expect(planDay(segs, const [], '2026-12-23').near, isEmpty);
    });

    test('the plan is recomputed from the log: a recorded stumble pauses new memorisation at once', () {
      final segs = [...library(), _seg('new', page: 151, halves: 1, isNew: true, on: '2026-12-23', surah: 7)];
      final before = planDay(segs, [_test('1', 'n77', '2026-12-22', errors: 0)], '2026-12-23');
      expect(before.newAllowed, true);
      final after = planDay(segs, [_test('1', 'n77', '2026-12-22', errors: 0), _test('2', 'new', '2026-12-23', errors: 4)], '2026-12-23');
      expect([after.newAllowed, after.newPausedReason], [false, 'stabilize_new']);
    });

    test('integer arithmetic only: no number of the state is fractional', () {
      final s = segmentState(_seg('a', rating10: 77), [_test('1', 'a', '2026-12-09', errors: 1)], '2027-02-03', const QuranSettings());
      for (final v in s.toJson().values) {
        expect(v is int || v is bool, true);
      }
    });
  });
}
