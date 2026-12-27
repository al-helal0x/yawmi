// OWNER: Member 5. The /quran/read page with FAKE text generated from the numbers only.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yawmi/features/quran/reader/mushaf_ayat.dart';
import 'package:yawmi/features/quran/reader/mushaf_logic.dart';
import 'package:yawmi/features/quran/reader/mushaf_marks.dart';
import 'package:yawmi/features/quran/reader/mushaf_page_view.dart';
import 'package:yawmi/features/quran/reader/mushaf_pages.dart';
import 'package:yawmi/features/quran/reader/mushaf_recite_bars.dart';
import 'package:yawmi/features/quran/reader/mushaf_tools.dart';
import 'package:yawmi/features/quran/reader/quran_reader_page.dart';
import 'package:yawmi/features/quran/reader/quran_reader_prefs.dart';
import 'package:yawmi/features/quran/reader/quran_reader_strings.dart';
import 'package:yawmi/features/quran/reader/quran_text.dart';
import 'package:yawmi/shared/quran_data.dart';

String _fake() => kQuranRows.map((r) => '${r[0]}|${r[1]}|w${r[0]}x${r[1]}').join('\n');

/// Single letters, not Quran text.
String _letters() => kQuranRows.map((r) => '${r[0]}|${r[1]}|ب ج د ه').join('\n');

/// Long press on the first ayah of a page (the right end of its first line).
Future<void> _pressFirstAyah(WidgetTester tester) async {
  final box = tester.getRect(find.byType(MushafAyat));
  await tester.longPressAt(Offset(box.right - 5, box.top + 26));
  await tester.pumpAndSettle();
}

Widget _app({int? page}) => MaterialApp(home: QuranReaderPage(initialPage: page));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    setQuranTextSourceForTest(() async => _fake());
  });
  tearDown(() => setQuranTextSourceForTest(null));

  testWidgets('الأدوات مخفية، وتظهر وتختفي بلمسة', (tester) async {
    await tester.pumpWidget(_app(page: 2));
    await tester.pumpAndSettle();
    expect(find.byType(MushafTools), findsNothing);

    await tester.tapAt(const Offset(400, 200));
    await tester.pumpAndSettle();
    expect(find.byType(MushafTools), findsOneWidget);
    expect(find.byTooltip(QuranReaderStrings.back), findsOneWidget);
    expect(find.text(QuranReaderStrings.ofPages(604)), findsOneWidget);

    await tester.tapAt(const Offset(400, 200));
    await tester.pumpAndSettle();
    expect(find.byType(MushafTools), findsNothing);
  });

  testWidgets('رجوع يعيد إلى الفهرس', (tester) async {
    await tester.pumpWidget(_app(page: 2));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 200));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(QuranReaderStrings.back));
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.resume), findsOneWidget);
  });

  testWidgets('المنزلق ينقل إلى صفحة ويحفظها', (tester) async {
    await tester.pumpWidget(_app(page: 2));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 200));
    await tester.pumpAndSettle();
    // right to left: the far left of the slider is the last page
    await tester.drag(find.byType(Slider), const Offset(-1000, 0));
    await tester.pumpAndSettle();
    expect(find.text(arabicDigits(604)), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getInt('quran_reader_page'), 604);
  });

  testWidgets('أ+ يكبّر الخط ويحفظه', (tester) async {
    await tester.pumpWidget(_app(page: 2));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 200));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranReaderStrings.fontUp));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getDouble('quran_reader_font'), kFontDefault + kFontStep);
  });

  testWidgets('المظهر يُختار ويُحفظ ويلوّن الصفحة', (tester) async {
    await tester.pumpWidget(_app(page: 2));
    await tester.pumpAndSettle();
    MushafPalette palette() => tester.widget<MushafPageView>(find.byType(MushafPageView)).palette;
    expect(palette().paper, const Color(0xFFFBF8EF));

    await tester.tapAt(const Offset(400, 200));
    await tester.pumpAndSettle();
    for (final (label, paper, theme) in const [
      (QuranReaderStrings.themeNight, Color(0xFF0F1716), ReaderTheme.night),
      (QuranReaderStrings.themeLight, Color(0xFFFFFFFF), ReaderTheme.light),
      (QuranReaderStrings.themePaper, Color(0xFFFBF8EF), ReaderTheme.paper),
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(palette().paper, paper);
      expect((await loadReaderPrefs()).theme, theme);
    }
  });

  test('الافتراضي من الإعداد القديم: الداكن المفعَّل يعني ليلي', () async {
    expect((await loadReaderPrefs()).theme, isNull);
    SharedPreferences.setMockInitialValues({'quran_reader_dark': true});
    expect((await loadReaderPrefs()).theme, ReaderTheme.night);
    SharedPreferences.setMockInitialValues({'quran_reader_dark': true, 'quran_reader_theme': 'light'});
    expect((await loadReaderPrefs()).theme, ReaderTheme.light);
  });

  testWidgets('علامة تأخذ أول آية في الصفحة، وسمّع يأخذ رقمها', (tester) async {
    final page = buildMushaf(kQuranRows).page(2);
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: MushafTools(
          page: page,
          pageCount: 604,
          pageAt: (n) => page,
          theme: ReaderTheme.paper,
          font: kFontDefault,
          onBack: () {},
          onIndex: () {},
          onPage: (n) {},
          onFont: (f) {},
          onTheme: (t) {},
          onBookmark: (s, a) => calls.add('mark $s:$a'),
          onRecite: (n) => calls.add('recite $n'),
        ),
      ),
    ));
    await tester.tap(find.text(QuranReaderStrings.bookmark));
    await tester.tap(find.text(QuranReaderStrings.recitePage));
    expect(calls, ['mark 2:1', 'recite 2']);
  });

  testWidgets('السحب نحو اليمين يقلب إلى التالية، ونحو اليسار إلى السابقة', (tester) async {
    await tester.pumpWidget(_app(page: 10));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PageView), const Offset(500, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text(arabicDigits(11)), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text(arabicDigits(10)), findsOneWidget);
  });

  testWidgets('بداية سورة: الإطار، والبسملة في سطر مستقل', (tester) async {
    // four fake words stand for the basmala, the fifth for the rest of the ayah
    setQuranTextSourceForTest(() async => kQuranRows.map((r) => '${r[0]}|${r[1]}|a b c d e').join('\n'));
    await tester.pumpWidget(_app(page: 2));
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.frameTitle(kSurahNames[1])), findsOneWidget);
    expect(find.text(QuranReaderStrings.medinan), findsOneWidget);
    expect(find.text(QuranReaderStrings.ayahCount(286)), findsOneWidget);
    expect(find.text('a b c d'), findsOneWidget);
  });

  test('عدد الآيات: آيات من 3 إلى 10 وآية بعدها', () {
    expect(QuranReaderStrings.ayahCount(7), '٧ آيات');
    expect(QuranReaderStrings.ayahCount(30), '٣٠ آية');
    expect(QuranReaderStrings.ayahCount(110), '١١٠ آيات');
    expect(QuranReaderStrings.ayahCount(286), '٢٨٦ آية');
  });

  testWidgets('الفهرس ثم صفحة ثم التالية، وتُحفظ الصفحة', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.resume), findsNothing);

    await tester.tap(find.text(kSurahNames[0]));
    await tester.pumpAndSettle();
    expect(find.text(arabicDigits(1)), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(500, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text(arabicDigits(2)), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getInt('quran_reader_page'), 2);
  });

  testWidgets('تابع من حيث وقفت', (tester) async {
    SharedPreferences.setMockInitialValues({'quran_reader_page': 50});
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranReaderStrings.resumeButton));
    await tester.pumpAndSettle();
    expect(find.text(arabicDigits(50)), findsOneWidget);
  });

  testWidgets('تعذّر تحميل الملف: رسالة محايدة ويبقى رقم الصفحة', (tester) async {
    setQuranTextSourceForTest(() async => throw StateError('no file'));
    await tester.pumpWidget(_app(page: 604));
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.textUnavailable), findsOneWidget);
    expect(find.text(arabicDigits(604)), findsOneWidget);
  });

  testWidgets('البحث: رقم الصفحة يعرض صف الانتقال', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '562');
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranReaderStrings.goToPageNumber(562)));
    await tester.pumpAndSettle();
    expect(find.text(arabicDigits(562)), findsOneWidget);
  });

  testWidgets('البحث باسم السورة، وبلا نتيجة رسالة محايدة', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), kSurahNames[66]);
    await tester.pumpAndSettle();
    expect(find.text(arabicDigits(67)), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.noResults), findsOneWidget);
  });

  testWidgets('علامة من الأدوات تُحفظ، وتظهر في علاماتي، وتُحذف', (tester) async {
    await tester.pumpWidget(_app(page: 2));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 200));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(QuranReaderStrings.addMark));
    await tester.pumpAndSettle();
    expect((await loadMarks()).map((m) => '${m.surah}:${m.ayah}'), ['2:1']);
    expect(find.byTooltip(QuranReaderStrings.removeMark), findsOneWidget);

    await tester.tap(find.byTooltip(QuranReaderStrings.back));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranReaderStrings.marksTab));
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.markTitle(kSurahNames[1], 1)), findsOneWidget);

    await tester.tap(find.byTooltip(QuranReaderStrings.deleteMark));
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.noMarks), findsOneWidget);
    expect(await loadMarks(), isEmpty);
  });

  test('العلامات: تُقرأ كما حُفظت، وغير الصالح يُترك', () async {
    await saveMarks(const [Bookmark(surah: 67, ayah: 2, at: 't2'), Bookmark(surah: 2, ayah: 255, at: 't1')]);
    expect((await loadMarks()).map((m) => '${m.surah}:${m.ayah}@${m.at}'), ['67:2@t2', '2:255@t1']);
    SharedPreferences.setMockInitialValues({'quran_reader_marks': '[{"surah":1,"ayah":8,"at":"t"},5]'});
    expect(await loadMarks(), isEmpty);
    SharedPreferences.setMockInitialValues({'quran_reader_marks': 'not json'});
    expect(await loadMarks(), isEmpty);
  });

  test('صفحة الآية من الصفوف الثابتة، لكل الآيات', () {
    for (final r in kQuranRows) {
      expect(pageOfAyah(r[0], r[1]), r[2]);
    }
  });

  testWidgets('لمسة مطوّلة: الخيارات، ووضع العلامة', (tester) async {
    setQuranTextSourceForTest(() async => _letters());
    await tester.pumpWidget(_app(page: 3));
    await tester.pumpAndSettle();
    await _pressFirstAyah(tester);
    expect(find.text(QuranReaderStrings.reciteFrom), findsOneWidget);
    await tester.tap(find.text(QuranReaderStrings.markHere));
    await tester.pumpAndSettle();
    final first = buildMushaf(kQuranRows).page(3).groups.first.ayahFrom;
    expect((await loadMarks()).map((m) => '${m.surah}:${m.ayah}'), ['2:$first']);
  });

  testWidgets('انسخ الآية: النص كما هو ثم السورة والرقم', (tester) async {
    setQuranTextSourceForTest(() async => _letters());
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(_app(page: 3));
    await tester.pumpAndSettle();
    await _pressFirstAyah(tester);
    await tester.tap(find.text(QuranReaderStrings.copyAyah));
    await tester.pumpAndSettle();
    final first = buildMushaf(kQuranRows).page(3).groups.first.ayahFrom;
    expect(copied, 'ب ج د ه\n${QuranReaderStrings.markTitle(kSurahNames[1], first)}');
  });

  testWidgets('سمّع هذه الصفحة: أظهر الآية ثم أنهيت', (tester) async {
    setQuranTextSourceForTest(() async => _letters());
    await tester.pumpWidget(_app(page: 3));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 200));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranReaderStrings.recitePage));
    await tester.pumpAndSettle();
    final first = buildMushaf(kQuranRows).page(3).groups.first.ayahFrom;
    expect(find.text(QuranReaderStrings.reciteTitle(first, 286)), findsOneWidget);

    await tester.tap(find.text(QuranReaderStrings.showAyah));
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.reciteTitle(first + 1, 286)), findsOneWidget);

    await tester.tap(find.text(QuranReaderStrings.reciteDone));
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.showAyah), findsNothing);
    expect(find.text(arabicDigits(3)), findsOneWidget);
  });

  testWidgets('بدء التسميع وإنهاؤه يبقيان موضع التمرير', (tester) async {
    // many ayahs and a big font: the page is taller than the screen
    SharedPreferences.setMockInitialValues({'quran_reader_font': 36.0});
    setQuranTextSourceForTest(() async => _letters());
    await tester.pumpWidget(_app(page: 535));
    await tester.pumpAndSettle();

    final scroll = find.ancestor(of: find.byType(MushafAyat), matching: find.byType(SingleChildScrollView));
    final scrollable = find.descendant(of: scroll, matching: find.byType(Scrollable));
    double offset() => tester.state<ScrollableState>(scrollable).position.pixels;
    await tester.drag(scroll, const Offset(0, -200));
    await tester.pumpAndSettle();
    final before = offset();
    expect(before, greaterThan(0));

    await tester.tapAt(const Offset(400, 200));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranReaderStrings.recitePage));
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.reciteDone), findsOneWidget);
    expect(offset(), before);

    await tester.tap(find.text(QuranReaderStrings.reciteDone));
    await tester.pumpAndSettle();
    expect(offset(), before);
  });

  testWidgets('أزرار التسميع تتميز عن الورقة في المظاهر الثلاثة', (tester) async {
    for (final theme in ReaderTheme.values) {
      final palette = MushafPalette.of(theme);
      await tester.pumpWidget(MaterialApp(
        home: Material(child: ReciteButtons(palette: palette, onShowAyah: () {}, onDone: () {})),
      ));
      final button = tester.widget<TextButton>(find.widgetWithText(TextButton, QuranReaderStrings.showAyah));
      expect(button.style!.backgroundColor!.resolve(<WidgetState>{}), isNot(palette.paper), reason: theme.name);
    }
  });
}
