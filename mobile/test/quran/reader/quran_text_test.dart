// OWNER: Member 5. Reader of the text file, with FAKE text only (never real ayahs).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/reader/quran_text.dart';

const _fake = '# notice one\n\n1|1|  alpha  \r\n# notice two\n1|2|beta|gamma\n2|1|delta\n';

void main() {
  tearDown(() => setQuranTextSourceForTest(null));

  test('تُهمل أسطر # والأسطر الفارغة، والنص كما هو بلا قص', () {
    final t = parseQuranText(_fake);
    expect(t.ayat(1, 1, 2), ['  alpha  ', 'beta|gamma']);
    expect(t.ayat(2, 1, 1), ['delta']);
    expect(t.noticeLines, ['# notice one', '# notice two']);
  });

  test('طلب غير صالح يعيد قائمة فارغة، وآية غائبة خطأ', () {
    final t = parseQuranText(_fake);
    expect(t.ayat(0, 1, 1), isEmpty);
    expect(t.ayat(115, 1, 1), isEmpty);
    expect(t.ayat(1, 0, 1), isEmpty);
    expect(t.ayat(1, 2, 1), isEmpty);
    expect(() => t.ayat(1, 1, 3), throwsStateError);
  });

  test('ملف بلا آيات أو بسطر غير مفهوم', () {
    expect(() => parseQuranText('# only\n'), throwsFormatException);
    expect(() => parseQuranText('no separators\n'), throwsFormatException);
  });

  test('loadAyat: فشل التحميل لا يُحفظ', () async {
    setQuranTextSourceForTest(() async => throw StateError('no file'));
    await expectLater(loadAyat(1, 1, 1), throwsStateError);
    setQuranTextSourceForTest(() async => _fake);
    expect(await loadAyat(1, 2, 2), ['beta|gamma']);
  });
}
