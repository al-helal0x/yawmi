// OWNER: Member 5 (round K). `/tasks?new=1&date=D`: the date is shown before saving and written to the new task.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yawmi/features/ideas/ideas_routes.dart';
import 'package:yawmi/features/ideas/task_logic.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

const _chip = Key('task-new-date');

Future<void> _open(WidgetTester tester, String location) async {
  final router = GoRouter(initialLocation: location, routes: ideasRoutes);
  await tester.pumpWidget(ProviderScope(child: MaterialApp.router(routerConfig: router)));
  await tester.pumpAndSettle();
}

Future<Idea> _add(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'مهمة');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
  return (await repoOf<Idea>().list()).single;
}

void main() {
  final now = DateTime.now();
  final later = todayIsoOf(DateTime(now.year, now.month, now.day + 5));

  setUp(() {
    RepoRegistry.register<Idea>(InMemoryRepo<Idea>(Idea.fromJson));
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
  });

  testWidgets('الموعد يظهر قبل الحفظ ويُكتب في المهمة', (tester) async {
    await _open(tester, '/tasks?new=1&date=$later');
    expect(find.byKey(_chip), findsOneWidget);
    expect((await _add(tester)).remindDate, later);
  });

  testWidgets('بلا date: لا موعد', (tester) async {
    await _open(tester, '/tasks?new=1');
    expect(find.byKey(_chip), findsNothing);
    expect((await _add(tester)).remindDate, null);
  });
}
