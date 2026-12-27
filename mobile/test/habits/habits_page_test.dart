// OWNER: Member 5 (round L). «عاداتي»: add a habit, then mark today.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/habits/habits_page.dart';
import 'package:yawmi/features/habits/habits_strings.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

Widget _app() => ProviderScope(
      child: MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: HabitsPage(clock: () => DateTime(2026, 12, 27, 10)),
        ),
      ),
    );

void main() {
  setUp(() {
    RepoRegistry.register<Habit>(InMemoryRepo<Habit>(Habit.fromJson));
    RepoRegistry.register<HabitLog>(InMemoryRepo<HabitLog>(HabitLog.fromJson));
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
  });

  testWidgets('add a habit and mark today', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.emptyTitle), findsOneWidget);

    await tester.tap(find.text(HabitsStrings.addShort));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'ورد');
    await tester.ensureVisible(find.text(HabitsStrings.add));
    await tester.tap(find.text(HabitsStrings.add));
    await tester.pumpAndSettle();
    expect(find.text('ورد'), findsOneWidget);

    final habit = (await repoOf<Habit>().list()).single;
    expect(habit.startDate, '2026-12-27');
    await tester.tap(find.byKey(ValueKey('day-${habit.id}-2026-12-27')));
    await tester.pumpAndSettle();
    expect((await repoOf<HabitLog>().list()).single.value, 1);
  });
}
