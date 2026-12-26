// OWNER: Member 4. The session screen: hidden text, marking an ayah, undo, postpone. The text here is a DUMMY.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/quran/ward/ayat_loader.dart';
import 'package:yawmi/features/quran/ward/quran_ward_page.dart';
import 'package:yawmi/features/quran/ward/quran_ward_strings.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

Future<List<String>> _dummy(int surah, int from, int to) async => [for (var a = from; a <= to; a++) 'نص وهمي $a'];

Future<void> _open(WidgetTester tester, {int segments = 1}) async {
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await repoOf<UserSettings>().upsert(UserSettings.create(quran: const {}));
  for (var p = 0; p < segments; p++) {
    await repoOf<QuranSegmentRow>().upsert(
        QuranSegmentRow.create(surah: 2, ayahFrom: 1 + p * 3, ayahTo: 3 + p * 3, page: 2 + p, rating10: 70, memorizedOn: '2026-12-01'));
  }
  await tester.pumpWidget(ProviderScope(
    overrides: [ayatLoaderProvider.overrideWithValue(_dummy)],
    child: const MaterialApp(home: QuranWardPage(surah: 2)),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
    RepoRegistry.register<QuranSegmentRow>(InMemoryRepo<QuranSegmentRow>(QuranSegmentRow.fromJson));
    RepoRegistry.register<QuranTestRow>(InMemoryRepo<QuranTestRow>(QuranTestRow.fromJson));
  });

  testWidgets('hidden until revealed; a marked ayah fills the count; undo is a soft delete', (tester) async {
    await _open(tester);
    expect(find.text('نص وهمي 2'), findsNothing);

    await tester.tap(find.text(QuranWardStrings.reveal));
    await tester.pumpAndSettle();
    await tester.tap(find.text('نص وهمي 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QuranWardStrings.record));
    await tester.pumpAndSettle();

    final row = (await repoOf<QuranTestRow>().list()).single;
    expect(row.errors, 1);
    expect(row.errorAyat, [2]);
    expect(find.text(QuranWardStrings.sessionDone), findsOneWidget);

    await tester.tap(find.text(QuranWardStrings.undo));
    await tester.pumpAndSettle();
    expect(await repoOf<QuranTestRow>().list(), isEmpty);
    expect((await repoOf<QuranTestRow>().get(row.id))!.deletedAt, isNotNull);
    expect(find.text(QuranWardStrings.reveal), findsOneWidget); // back, with the text hidden again
  });

  testWidgets('postpone shows the next segment and writes nothing', (tester) async {
    await _open(tester, segments: 2);
    final first = QuranWardStrings.range(2, 1, 3, 2);
    final second = QuranWardStrings.range(3, 4, 6, 2);
    expect(find.text(first), findsOneWidget);
    await tester.tap(find.text(QuranWardStrings.postpone));
    await tester.pumpAndSettle();
    expect(find.text(second), findsOneWidget);
    expect(await repoOf<QuranTestRow>().list(), isEmpty);
  });
}
