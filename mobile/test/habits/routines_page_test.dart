// OWNER: Member 5 (round M). Routines: add a list, then mark, undo and skip a step.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/habits/habits_strings.dart';
import 'package:yawmi/features/habits/routine_page.dart';
import 'package:yawmi/features/habits/routines_page.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

Widget _app(Widget page) => ProviderScope(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: page)),
    );

DateTime _clock() => DateTime(2026, 12, 27, 6, 35);

void main() {
  setUp(() {
    RepoRegistry.register<StepList>(InMemoryRepo<StepList>(StepList.fromJson));
    RepoRegistry.register<StepLog>(InMemoryRepo<StepLog>(StepLog.fromJson));
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
  });

  testWidgets('add a list with one step', (tester) async {
    await tester.pumpWidget(_app(const RoutinesPage(clock: _clock)));
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.noRoutines), findsOneWidget);

    await tester.tap(find.text(HabitsStrings.addRoutineShort));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'الصباح');
    await tester.enterText(find.byType(TextField).at(1), 'ورد');
    await tester.ensureVisible(find.text(HabitsStrings.saveRoutine));
    await tester.tap(find.text(HabitsStrings.saveRoutine));
    await tester.pumpAndSettle();

    final list = (await repoOf<StepList>().list()).single;
    expect(list.title, 'الصباح');
    expect(list.startDate, '2026-12-27');
    expect((list.steps['items'] as List).single['minutes'], 10);
    expect(find.text('الصباح'), findsOneWidget);
  });

  testWidgets('done, undo and skip write one governing row', (tester) async {
    final list = await repoOf<StepList>().upsert(StepList.create(
      title: 'الصباح',
      startTime: '06:30',
      startDate: '2026-12-27',
      steps: {
        'items': [
          {'id': 's1', 'title': 'ورد', 'minutes': 20},
        ],
      },
    ));
    await tester.pumpWidget(_app(RoutinePage(listId: list.id, clock: _clock)));
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.minutesLeft(15)), findsOneWidget);

    Future<String> tapAndRead(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      return (await repoOf<StepLog>().list()).single.state;
    }

    expect(await tapAndRead(HabitsStrings.stepDone), 'done');
    expect(await tapAndRead(HabitsStrings.undo), 'none');
    expect(await tapAndRead(HabitsStrings.stepSkip), 'skipped');
  });
}
