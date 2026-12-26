// OWNER: Member 5. The /quran/read page with FAKE text generated from the numbers only.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yawmi/features/quran/reader/quran_reader_page.dart';
import 'package:yawmi/features/quran/reader/quran_reader_strings.dart';
import 'package:yawmi/features/quran/reader/quran_text.dart';
import 'package:yawmi/shared/quran_data.dart';

String _fake() => kQuranRows.map((r) => '${r[0]}|${r[1]}|w${r[0]}x${r[1]}').join('\n');

Widget _app({int? page}) => MaterialApp(home: QuranReaderPage(initialPage: page));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    setQuranTextSourceForTest(() async => _fake());
  });
  tearDown(() => setQuranTextSourceForTest(null));

  testWidgets('الفهرس ثم صفحة ثم التالية، وتُحفظ الصفحة', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.resume), findsNothing);

    await tester.tap(find.text('1. ${kSurahNames[0]}'));
    await tester.pumpAndSettle();
    expect(find.textContaining(QuranReaderStrings.page(1)), findsOneWidget);

    await tester.tap(find.byTooltip(QuranReaderStrings.nextPage));
    await tester.pumpAndSettle();
    expect(find.textContaining(QuranReaderStrings.page(2)), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getInt('quran_reader_page'), 2);
  });

  testWidgets('تابع من حيث وقفت', (tester) async {
    SharedPreferences.setMockInitialValues({'quran_reader_page': 50});
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranReaderStrings.resume));
    await tester.pumpAndSettle();
    expect(find.textContaining(QuranReaderStrings.page(50)), findsOneWidget);
  });

  testWidgets('تعذّر تحميل الملف: رسالة محايدة ويبقى رقم الصفحة', (tester) async {
    setQuranTextSourceForTest(() async => throw StateError('no file'));
    await tester.pumpWidget(_app(page: 604));
    await tester.pumpAndSettle();
    expect(find.text(QuranReaderStrings.textUnavailable), findsOneWidget);
    expect(find.textContaining(QuranReaderStrings.page(604)), findsOneWidget);
  });
}
