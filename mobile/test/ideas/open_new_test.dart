// OWNER: Member 5. `?new=1` on /tasks, /goals and /journal: one form, then a clean address; cancel writes nothing.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yawmi/features/goals/goals_routes.dart';
import 'package:yawmi/features/goals/goals_strings.dart';
import 'package:yawmi/features/ideas/ideas_routes.dart';
import 'package:yawmi/features/journal/journal_editor.dart';
import 'package:yawmi/features/journal/journal_routes.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

GoRouter _router(String location) => GoRouter(initialLocation: location, routes: [...ideasRoutes, ...goalsRoutes, ...journalRoutes]);

Widget _app(GoRouter router) => ProviderScope(child: MaterialApp.router(routerConfig: router));

String _location(GoRouter r) => r.routerDelegate.currentConfiguration.uri.toString();

void main() {
  setUp(() {
    // the voice recorder of the journal editor has no platform side in tests
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.llfbandit.record/messages'), (call) async => null);
    RepoRegistry.register<Idea>(InMemoryRepo<Idea>(Idea.fromJson));
    RepoRegistry.register<Goal>(InMemoryRepo<Goal>(Goal.fromJson));
    RepoRegistry.register<Activity>(InMemoryRepo<Activity>(Activity.fromJson));
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
    RepoRegistry.register<JournalEntry>(InMemoryRepo<JournalEntry>(JournalEntry.fromJson));
  });

  testWidgets('المهام: يُركَّز حقل الإضافة ويُنظَّف العنوان', (tester) async {
    final router = _router('/tasks?new=1');
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    expect(_location(router), '/tasks');
    expect(await repoOf<Idea>().list(), isEmpty);
  });

  testWidgets('اليومية: نموذج واحد، والإغلاق لا يكتب، ويُفتح ثانيةً عند الطلب', (tester) async {
    final router = _router('/journal?new=1');
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditor), findsOneWidget);
    expect(_location(router), '/journal');

    Navigator.of(tester.element(find.byType(JournalEditor))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditor), findsNothing);
    expect(await repoOf<JournalEntry>().list(), isEmpty);

    router.go('/journal?new=1');
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditor), findsOneWidget);
  });

  testWidgets('ما أنجزته: مع أكثر من هدف يُختار الهدف أولاً', (tester) async {
    await repoOf<Goal>().upsert(Goal.create(title: 'g1'));
    await repoOf<Goal>().upsert(Goal.create(title: 'g2'));
    final router = _router('/goals?new=1');
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();
    expect(find.text(GoalsStrings.achievementTitle), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'g2'));
    await tester.pumpAndSettle();
    expect(find.text('${GoalsStrings.logTitle} — g2'), findsOneWidget);
    expect(_location(router), '/goals');
    expect(await repoOf<Activity>().list(), isEmpty);
  });
}
