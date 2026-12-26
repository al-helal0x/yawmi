// OWNER: Member 5. The /quran page ("محفوظي"): off state, switching on, adding a range, listing, deleting, switching off.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/library/quran_library_page.dart';
import 'package:yawmi/features/quran/library/quran_library_strings.dart';
import 'package:yawmi/features/quran/reader/quran_reader_strings.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

Widget _app() => const ProviderScope(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: QuranLibraryPage())),
    );

void _bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Opens one of the two screens behind the buttons of the home page.
Future<void> _openScreen(WidgetTester tester, String button) async {
  await tester.tap(find.text(button));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
    RepoRegistry.register<QuranSegmentRow>(InMemoryRepo<QuranSegmentRow>(QuranSegmentRow.fromJson));
    RepoRegistry.register<QuranTestRow>(InMemoryRepo<QuranTestRow>(QuranTestRow.fromJson));
  });

  testWidgets('مطفأة: شرح قصير وزر تفعيل فقط، والعنوان ظاهر', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(QuranLibraryStrings.title), findsOneWidget);
    expect(find.text(QuranLibraryStrings.offBody), findsOneWidget);
    expect(find.text(QuranLibraryStrings.enable), findsOneWidget);
    expect(find.text(QuranLibraryStrings.addTitle), findsNothing);
  });

  testWidgets('التفعيل يكتب إعداد التفعيل ويُظهر الورد والخريطة والزرين', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranLibraryStrings.enable));
    await tester.pumpAndSettle();

    final rows = await repoOf<UserSettings>().list();
    expect(rows.single.quran, isNotNull);
    expect((rows.single.quran!['focus'] as Map).containsKey('5'), isTrue);

    expect(find.text(QuranLibraryStrings.todayLink), findsOneWidget);
    expect(find.text(QuranLibraryStrings.juzMapTitle), findsOneWidget);
    // the juz cells show numbers; their strength is in the tooltip
    expect(find.byWidgetPredicate((w) => w is Tooltip && (w.message ?? '').endsWith(QuranLibraryStrings.none)), findsNWidgets(30));
    expect(find.text(QuranLibraryStrings.settingsTitle), findsOneWidget);
    expect(find.text(QuranLibraryStrings.addTitle), findsOneWidget);
    expect(find.text(QuranLibraryStrings.empty), findsOneWidget);
  });

  testWidgets('إضافة محفوظ ثم ظهور سورته في الصفحة الرئيسة', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranLibraryStrings.enable));
    await tester.pumpAndSettle();
    await _openScreen(tester, QuranLibraryStrings.addTitle);

    final fields = find.widgetWithText(TextField, QuranLibraryStrings.ayahLabel);
    await tester.enterText(fields.first, '1');
    await tester.enterText(fields.last, '7');
    await tester.pumpAndSettle();
    expect(find.text(QuranLibraryStrings.preview(1, 0)), findsOneWidget);

    await tester.tap(find.text(QuranLibraryStrings.add));
    await tester.pumpAndSettle();
    final segs = await repoOf<QuranSegmentRow>().list();
    expect(segs.length, 1);
    expect([segs.single.surah, segs.single.ayahFrom, segs.single.ayahTo, segs.single.page, segs.single.rating10], [1, 1, 7, 1, 70]);
    // adding the same range again is all skipped: the button is off and the message says so
    expect(find.text(QuranLibraryStrings.allExist), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('surah-1')), findsOneWidget);
    expect(find.byTooltip('${QuranReaderStrings.juz(1)}: ${QuranLibraryStrings.solid}'), findsOneWidget); // added today
  });

  testWidgets('مدى معكوس: رسالة محايدة ولا إضافة', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranLibraryStrings.enable));
    await tester.pumpAndSettle();
    await _openScreen(tester, QuranLibraryStrings.addTitle);
    final fields = find.widgetWithText(TextField, QuranLibraryStrings.ayahLabel);
    await tester.enterText(fields.first, '5');
    await tester.enterText(fields.last, '2');
    await tester.pumpAndSettle();
    expect(find.text(QuranLibraryStrings.rangeInvalid), findsOneWidget);
    final add = tester.widget<FilledButton>(find.widgetWithText(FilledButton, QuranLibraryStrings.add));
    expect(add.onPressed, isNull);
    expect((await repoOf<QuranSegmentRow>().list()), isEmpty);
  });

  testWidgets('الإيقاف يكتب null ولا يحذف المقاطع', (tester) async {
    _bigScreen(tester);
    await repoOf<QuranSegmentRow>().upsert(QuranSegmentRow.create(surah: 1, ayahFrom: 1, ayahTo: 7, page: 1, rating10: 70, memorizedOn: '2026-12-01'));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranLibraryStrings.enable));
    await tester.pumpAndSettle();
    await _openScreen(tester, QuranLibraryStrings.settingsTitle);

    await tester.tap(find.text(QuranLibraryStrings.disable));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranLibraryStrings.confirm));
    await tester.pumpAndSettle();

    expect((await repoOf<UserSettings>().list()).single.quran, isNull);
    expect((await repoOf<QuranSegmentRow>().list()).length, 1);
    expect(find.text(QuranLibraryStrings.enable), findsOneWidget);
  });

  testWidgets('حفظ الإعدادات يدمج ولا يمحو focus', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranLibraryStrings.enable));
    await tester.pumpAndSettle();
    await _openScreen(tester, QuranLibraryStrings.settingsTitle);

    await tester.enterText(find.widgetWithText(TextField, QuranLibraryStrings.nearMin), '15');
    await tester.tap(find.text(QuranLibraryStrings.saveSettings));
    await tester.pumpAndSettle();
    final q = (await repoOf<UserSettings>().list()).single.quran!;
    expect(q['near_min'], 15);
    expect((q['focus'] as Map).containsKey('6'), isTrue);

    // out of range: nothing is written
    await tester.enterText(find.widgetWithText(TextField, QuranLibraryStrings.nearMin), '500');
    await tester.tap(find.text(QuranLibraryStrings.saveSettings));
    await tester.pumpAndSettle();
    expect(find.text(QuranLibraryStrings.numberInvalid), findsOneWidget);
    expect((await repoOf<UserSettings>().list()).single.quran!['near_min'], 15);
  });
}
