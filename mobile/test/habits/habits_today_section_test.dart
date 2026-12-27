// OWNER: Member 5 (round L). «عاداتي» on «اليوم»: the one-line link, then the counter and a tick.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/habits/habits_strings.dart';
import 'package:yawmi/features/habits/habits_today_section.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

Widget _app() => ProviderScope(
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: HabitsTodaySection(clock: () => DateTime(2026, 12, 27, 10)))),
      ),
    );

void main() {
  setUp(() {
    RepoRegistry.register<Habit>(InMemoryRepo<Habit>(Habit.fromJson));
    RepoRegistry.register<HabitLog>(InMemoryRepo<HabitLog>(HabitLog.fromJson));
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
  });

  testWidgets('with no habit there is one link line', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.noneYet), findsOneWidget);
    expect(find.text(HabitsStrings.title), findsNothing);
  });

  testWidgets('ticking a habit moves the counter', (tester) async {
    final habit = await repoOf<Habit>().upsert(Habit.create(title: 'ورد', startDate: '2026-12-01'));
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.dayCount(0, 1)), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('today-${habit.id}')));
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.dayCount(1, 1)), findsOneWidget);
  });
}
