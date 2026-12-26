// OWNER: Member 5. Pages 1..604 from the static rows (numbers only).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/reader/mushaf_pages.dart';
import 'package:yawmi/shared/quran_data.dart';

void main() {
  final m = buildMushaf(kQuranRows);

  test('الصفحات 1..604 متتالية وتغطي كل الآيات مرة واحدة', () {
    expect(m.pages.map((p) => p.number).toList(), List<int>.generate(604, (i) => i + 1));
    var count = 0;
    for (final p in m.pages) {
      expect(p.groups, isNotEmpty);
      for (final g in p.groups) {
        count += g.ayahTo - g.ayahFrom + 1;
      }
    }
    expect(count, kQuranRows.length);
  });

  test('فهرس السور والأجزاء', () {
    expect(m.surahStart.length, 114);
    expect(m.juzStart.length, 30);
    expect(m.surahStart[1], 1);
    expect(m.surahStart[2], 2);
    expect(m.surahStart[114], 604);
    expect(m.juzStart[1], 1);
  });

  test('حدود رقم الصفحة والأرقام العربية', () {
    expect(m.clampPage(0), 1);
    expect(m.clampPage(900), 604);
    expect(arabicDigits(286), '٢٨٦');
  });
}
