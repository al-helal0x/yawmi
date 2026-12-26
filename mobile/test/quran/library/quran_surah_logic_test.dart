// OWNER: Member 5. Last recitation and marked ayahs. Numbers only.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/library/quran_surah_logic.dart';
import 'package:yawmi/shared/models/models.dart';

QuranTestRow _t(String seg, String day, int hour, {List<int> ayat = const []}) =>
    QuranTestRow.create(segmentId: seg, testedOn: day, at: DateTime.utc(2026, 1, 1, hour), errors: ayat.length, errorAyat: ayat);

void main() {
  test('آخر تسميع بالتاريخ ثم الوقت', () {
    final tests = [_t('a', '2026-01-02', 9), _t('a', '2026-01-03', 8), _t('a', '2026-01-03', 10), _t('b', '2026-02-01', 1)];
    expect(latestTest('a', tests)!.at.hour, 10);
    expect(latestTest('z', tests), isNull);
  });

  test('آيات التعثر من مقاطع السورة وحدها وبعدد المرات', () {
    final tests = [
      _t('a', '2026-01-02', 9, ayat: [5, 2]),
      _t('a', '2026-01-03', 9, ayat: [5]),
      _t('x', '2026-01-03', 9, ayat: [7]),
    ];
    final got = stumbleAyat({'a'}, tests);
    expect(got.map((s) => [s.ayah, s.times]).toList(), [
      [2, 1],
      [5, 2],
    ]);
  });
}
