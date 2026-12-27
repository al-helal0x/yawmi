// OWNER: Member 5 (round M). The routine card on «اليوم».
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/habits/habits_strings.dart';
import 'package:yawmi/features/habits/steps_today_card.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

DateTime _clock() => DateTime(2026, 12, 27, 7);

Widget _app() => const ProviderScope(
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: StepsTodayCard(clock: _clock)))),
    );

void main() {
  setUp(() {
    RepoRegistry.register<StepList>(InMemoryRepo<StepList>(StepList.fromJson));
    RepoRegistry.register<StepLog>(InMemoryRepo<StepLog>(StepLog.fromJson));
  });

  testWidgets('with no list there is one link line', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.addRoutine), findsOneWidget);
    expect(find.text(HabitsStrings.routines), findsNothing);
  });

  testWidgets('a due list shows its counter and current step', (tester) async {
    final list = await repoOf<StepList>().upsert(StepList.create(
      title: 'الصباح',
      startTime: '06:30',
      startDate: '2026-12-01',
      steps: {
        'items': [
          {'id': 'a', 'title': 'رياضة', 'minutes': 15},
          {'id': 'b', 'title': 'ورد', 'minutes': 20},
        ],
      },
    ));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.stepsDone(0, 2)), findsOneWidget);
    expect(find.text(HabitsStrings.currentStep('رياضة')), findsOneWidget);

    await repoOf<StepLog>().upsert(StepLog.create(listId: list.id, stepId: 'a', date: '2026-12-27', state: 'done'));
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.stepsDone(1, 2)), findsOneWidget);
    expect(find.text(HabitsStrings.currentStep('ورد')), findsOneWidget);
  });
}
