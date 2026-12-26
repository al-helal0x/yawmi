// OWNER: Member 5. /quran/surah/:n and its links, through the real routes of the library.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yawmi/features/quran/library/quran_library_routes.dart';
import 'package:yawmi/features/quran/library/quran_library_strings.dart';
import 'package:yawmi/features/quran/reader/quran_reader_strings.dart';
import 'package:yawmi/features/quran/reader/quran_text.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/quran_data.dart';
import 'package:yawmi/shared/repo.dart';

/// The real library routes; the recitation page belongs to another member, so a stub shows its address.
Widget _app(String location) => ProviderScope(
      child: MaterialApp.router(
        routerConfig: GoRouter(initialLocation: location, routes: [
          ...quranLibraryRoutes,
          GoRoute(path: '/quran/today', builder: (c, s) => Scaffold(body: Text('today:${s.uri.queryParameters['surah']}'))),
        ]),
      ),
    );

void _bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    setQuranTextSourceForTest(() async => kQuranRows.map((r) => '${r[0]}|${r[1]}|w').join('\n'));
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
    RepoRegistry.register<QuranSegmentRow>(InMemoryRepo<QuranSegmentRow>(QuranSegmentRow.fromJson));
    RepoRegistry.register<QuranTestRow>(InMemoryRepo<QuranTestRow>(QuranTestRow.fromJson));
    await repoOf<QuranSegmentRow>()
        .upsert(QuranSegmentRow.create(surah: 1, ayahFrom: 1, ayahTo: 7, page: 1, rating10: 70, memorizedOn: '2026-01-01'));
  });
  tearDown(() => setQuranTextSourceForTest(null));

  testWidgets('من السورة إلى المصحف', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_app('/quran/surah/1'));
    await tester.pumpAndSettle();
    expect(find.text(QuranLibraryStrings.surahTitle(kSurahNames[0])), findsOneWidget);
    expect(find.textContaining(QuranLibraryStrings.neverRecited), findsOneWidget);
    await tester.tap(find.text(QuranLibraryStrings.openInMushaf));
    await tester.pumpAndSettle();
    expect(find.textContaining(QuranReaderStrings.page(1)), findsOneWidget);
  });

  testWidgets('حذف المقطع حذفاً ناعماً', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_app('/quran/surah/1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(QuranLibraryStrings.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranLibraryStrings.delete).last);
    await tester.pumpAndSettle();
    expect(await repoOf<QuranSegmentRow>().list(), isEmpty);
    expect(find.text(QuranLibraryStrings.empty), findsOneWidget);
  });

  testWidgets('رقم غير صالح: رسالة محايدة', (tester) async {
    await tester.pumpWidget(_app('/quran/surah/200'));
    await tester.pumpAndSettle();
    expect(find.text(QuranLibraryStrings.noSuchSurah), findsOneWidget);
  });

  testWidgets('«سمّع هذه السورة» يظهر مع التفعيل ويحمل رقم السورة', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_app('/quran'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranLibraryStrings.enable));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('surah-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranLibraryStrings.reciteSurah));
    await tester.pumpAndSettle();
    expect(find.text('today:1'), findsOneWidget);
  });
}
