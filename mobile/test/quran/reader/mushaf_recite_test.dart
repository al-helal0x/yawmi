// OWNER: Member 5. Recitation on the page, and the real file through the display units.
// No Quran text here: fake single letters, or the text read from the bundled asset.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/reader/mushaf_logic.dart';
import 'package:yawmi/features/quran/reader/mushaf_pages.dart';
import 'package:yawmi/features/quran/reader/mushaf_recite.dart';
import 'package:yawmi/features/quran/reader/quran_text_parser.dart';
import 'package:yawmi/shared/quran_data.dart';

void main() {
  final mushaf = buildMushaf(kQuranRows);
  final fake = parseQuranText(kQuranRows.map((r) => '${r[0]}|${r[1]}|ب ج د ه').join('\n'));

  test('أول وحدتين ظاهرتان، والكشف بالكلمة ثم بالآية', () {
    // page 3 holds ayahs of surah 2 only, none of them the first
    final first = AyahRef(2, mushaf.page(3).groups.first.ayahFrom);
    final second = AyahRef(2, first.ayah + 1);
    final s = startRecite(mushaf.page(3), fake);
    expect(s.unitsOf(first), ['ب', 'ج', 'د', 'ه']);
    expect([for (var i = 0; i < 4; i++) s.isHidden(first, i)], [false, false, true, true]);
    expect(s.current, first);
    s.reveal(first, 2);
    expect(s.isHidden(first, 2), isFalse);
    expect(s.current, first);
    s.revealCurrent();
    expect(s.current, second);
  });

  test('من آية بعينها: ما قبلها خارج التسميع', () {
    final start = AyahRef(2, mushaf.page(3).groups.first.ayahFrom);
    final from = AyahRef(2, start.ayah + 2);
    final s = startRecite(mushaf.page(3), fake, from);
    expect(s.unitsOf(start), isNull);
    expect(s.current, from);
  });

  test('وحدات كل آيات الملف تعيد النص حرفياً', () {
    final path = ['assets/quran/quran-uthmani.txt', 'mobile/assets/quran/quran-uthmani.txt']
        .firstWhere((p) => File(p).existsSync());
    final text = parseQuranText(File(path).readAsStringSync());
    var different = 0;
    for (final r in kQuranRows) {
      final rest = splitBasmala(r[0], r[1], text.ayat(r[0], r[1], r[1]).single).rest;
      if (units(rest).join(' ') != rest) different++;
    }
    expect(different, 0);
  });
}
