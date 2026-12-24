// OWNER: Member 5. Quran positions and segment ranges against contracts/test_vectors/quran_ranges.json (every case),
// and the integrity of contracts/quran_positions.json. Numbers only.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/ranges/ranges.dart';

Map<String, dynamic> _json(String name) {
  for (final p in ['../contracts/$name', 'contracts/$name']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('$name not found (run flutter test from mobile/)');
}

List<QuranRow> _rows() {
  final doc = _json('quran_positions.json');
  return [
    for (final r in (doc['rows'] as List)) [for (final x in (r as List)) x as int],
  ];
}

void main() {
  final rows = _rows();
  final vec = _json('test_vectors/quran_ranges.json');

  group('quran_positions.json: سلامة البيانات', () {
    test('6236 صفاً بلا تكرار و114 سورة', () {
      expect(rows.length, 6236);
      expect(rows.every((r) => r.length == 6), isTrue);
      final keys = {for (final r in rows) '${r[kRowSurah]}:${r[kRowAyah]}'};
      expect(keys.length, 6236);
      expect({for (final r in rows) r[kRowSurah]}.length, 114);
      expect(rows.first[kRowSurah], 1);
      expect(rows.last[kRowSurah], 114);
    });

    test('آيات كل سورة متصلة من 1 دون نقص', () {
      final count = <int, int>{};
      final maxAyah = <int, int>{};
      for (final r in rows) {
        count[r[kRowSurah]] = (count[r[kRowSurah]] ?? 0) + 1;
        final m = maxAyah[r[kRowSurah]] ?? 0;
        if (r[kRowAyah] > m) maxAyah[r[kRowSurah]] = r[kRowAyah];
      }
      for (var s = 1; s <= 114; s++) {
        expect(maxAyah[s], count[s], reason: 'surah $s');
      }
    });

    test('الصفحات 1..604 والأجزاء 1..30 والأحزاب 1..60 والأرباع 1..240: كلها حاضرة وغير متناقصة', () {
      void check(int col, int max, String name) {
        final seen = <int>{};
        var prev = 0;
        for (final r in rows) {
          final v = r[col];
          expect(v >= prev, isTrue, reason: '$name decreases at ${r[kRowSurah]}:${r[kRowAyah]}');
          expect(v >= 1 && v <= max, isTrue, reason: '$name out of range');
          seen.add(v);
          prev = v;
        }
        expect(seen.length, max, reason: '$name has gaps');
        expect(seen.first, 1);
        expect(seen.last, max);
      }

      check(kRowPage, 604, 'page');
      check(kRowJuz, 30, 'juz');
      check(kRowHizb, 60, 'hizb');
      check(kRowRub, 240, 'rub');
    });
  });

  group('positionOf (quran_ranges.json)', () {
    for (final c in (vec['positions'] as List)) {
      final m = Map<String, dynamic>.from(c as Map);
      test('${m['surah']}:${m['ayah']}', () {
        final got = positionOf(rows, m['surah'] as int, m['ayah'] as int);
        final want = m['expected'];
        if (want == null) {
          expect(got, isNull);
        } else {
          final w = Map<String, dynamic>.from(want as Map);
          expect(got, QuranPosition(page: w['page'] as int, juz: w['juz'] as int, hizb: w['hizb'] as int, rub: w['rub'] as int));
        }
      });
    }
  });

  group('splitRange (quran_ranges.json)', () {
    for (final c in (vec['ranges'] as List)) {
      final m = Map<String, dynamic>.from(c as Map);
      final from = [for (final x in (m['from'] as List)) x as int];
      final to = [for (final x in (m['to'] as List)) x as int];
      test('${from[0]}:${from[1]} -> ${to[0]}:${to[1]}', () {
        final got = splitRange(rows, from[0], from[1], to[0], to[1]);
        final want = m['expected'];
        if (want == null) {
          expect(got, isNull);
          return;
        }
        final expected = [
          for (final x in (want as List))
            QuranRangeSegment(
              surah: (x as Map)['surah'] as int,
              page: x['page'] as int,
              ayahFrom: x['ayah_from'] as int,
              ayahTo: x['ayah_to'] as int,
              halves: x['halves'] as int,
            ),
        ];
        expect(got, expected);
      });
    }
  });

  group('خصائص عامة', () {
    test('مدى السورة كلها يغطي كل آياتها بلا تداخل، ومقطع لكل (صفحة، سورة)', () {
      final segs = splitRange(rows, 18, 1, 18, 110)!;
      var ayah = 1;
      for (final s in segs) {
        expect(s.surah, 18);
        expect(s.ayahFrom, ayah);
        expect(s.ayahTo >= s.ayahFrom, isTrue);
        ayah = s.ayahTo + 1;
      }
      expect(ayah, 111);
      expect({for (final s in segs) s.page}.length, segs.length);
    });

    test('آية واحدة تعطي مقطعاً واحداً', () {
      final segs = splitRange(rows, 112, 3, 112, 3)!;
      expect(segs.length, 1);
      expect([segs.single.ayahFrom, segs.single.ayahTo, segs.single.halves], [3, 3, 1]);
    });

    test('مدى معكوس أو مجهول أو آية 0: null', () {
      expect(splitRange(rows, 3, 5, 3, 4), isNull);
      expect(splitRange(rows, 4, 1, 3, 1), isNull);
      expect(splitRange(rows, 115, 1, 115, 2), isNull);
      expect(splitRange(rows, 2, 0, 2, 5), isNull);
      expect(positionOf(rows, 1, 0), isNull);
    });

    test('مدى المصحف كله يغطي الآيات الـ6236 مرة واحدة', () {
      final all = splitRange(rows, 1, 1, 114, 6)!;
      expect(all.fold<int>(0, (s, x) => s + x.ayahTo - x.ayahFrom + 1), 6236);
    });
  });
}
