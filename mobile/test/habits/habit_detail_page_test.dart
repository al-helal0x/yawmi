// OWNER: Member 5 (round L). Correcting a past day from the detail page, and the month board.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/habits/habit_detail_page.dart';
import 'package:yawmi/features/habits/habits_month_page.dart';
import 'package:yawmi/features/habits/habits_strings.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

DateTime _clock() => DateTime(2026, 12, 27, 10);

void main() {
  late Habit habit;

  setUp(() async {
    RepoRegistry.register<Habit>(InMemoryRepo<Habit>(Habit.fromJson));
    RepoRegistry.register<HabitLog>(InMemoryRepo<HabitLog>(HabitLog.fromJson));
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
    habit = await repoOf<Habit>().upsert(Habit.create(title: 'ورد', startDate: '2026-12-01'));
  });

  testWidgets('a past day can be corrected', (tester) async {
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: HabitDetailPage(habitId: habit.id, clock: _clock))));
    await tester.pumpAndSettle();
    final day = find.byKey(const ValueKey('cal-2026-12-20'));
    await tester.ensureVisible(day);
    await tester.tap(day);
    await tester.pumpAndSettle();
    final row = (await repoOf<HabitLog>().list()).single;
    expect(row.date, '2026-12-20');
    expect(row.value, 1);
  });

  testWidgets('the month board opens', (tester) async {
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: HabitsMonthPage(clock: _clock))));
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.today), findsOneWidget);
  });
}
