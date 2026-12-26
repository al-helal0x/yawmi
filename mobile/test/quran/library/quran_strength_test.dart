// OWNER: Member 5. Strength categories (contracts/quran_reader.md section 3). Numbers only.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/library/quran_strength.dart';
import 'package:yawmi/shared/models/models.dart';

QuranSegmentRow _seg(int surah, int from, int to, {int page = 1, String on = '2026-01-01', int rating10 = 0}) =>
    QuranSegmentRow.create(surah: surah, ayahFrom: from, ayahTo: to, page: page, halves: 2, rating10: rating10, memorizedOn: on);

void main() {
  test('حدود الفئات بالألف من أقصى r', () {
    expect(strengthOf(1000, failing: false), QuranStrength.solid);
    expect(strengthOf(900, failing: false), QuranStrength.solid);
    expect(strengthOf(899, failing: false), QuranStrength.soon);
    expect(strengthOf(700, failing: false), QuranStrength.soon);
    expect(strengthOf(699, failing: false), QuranStrength.weak);
    expect(strengthOf(1000, failing: true), QuranStrength.weak);
  });

  test('القوة من المحرك، والسورة بأضعف مقاطعها، والأحوج أولاً', () {
    // rating 0 => s10 = 30: after 20 days r = 574, after 5 days 844, on the same day 1000
    final segs = segmentStrengths(
      [
        _seg(1, 1, 7),
        _seg(1, 1, 7, on: '2026-01-21'),
        _seg(112, 1, 4, page: 604, on: '2026-01-16'),
        _seg(114, 1, 6, page: 604, on: '2026-01-21'),
      ],
      const [],
      '2026-01-21',
      const {},
    );
    expect(segs.map((s) => s.r).toList(), [574, 1000, 844, 1000]);
    final surahs = surahStrengths(segs);
    expect(surahs.map((s) => s.surah).toList(), [1, 112, 114]);
    expect(surahs.map((s) => s.strength).toList(), [QuranStrength.weak, QuranStrength.soon, QuranStrength.solid]);
    expect(surahs.first.count, 2);

    final juz = juzStrengths(segs);
    expect(juz, {1: QuranStrength.weak, 30: QuranStrength.soon});
  });

  test('المحذوف لا يُحسب', () {
    final s = _seg(1, 1, 7);
    final gone = QuranSegmentRow.fromJson({...s.toJson(), 'deleted_at': '2026-01-02T00:00:00Z'});
    expect(segmentStrengths([gone], const [], '2026-01-21', const {}), isEmpty);
  });
}
