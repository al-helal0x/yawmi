// OWNER: Member 5 (round M). Year, weekly review and week stats pages.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/habits/habits_strings.dart';
import 'package:yawmi/features/habits/review_page.dart';
import 'package:yawmi/features/habits/week_stats_page.dart';
import 'package:yawmi/features/habits/year_page.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/repo.dart';

Widget _app(Widget page) => ProviderScope(
      child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: page)),
    );

DateTime _clock() => DateTime(2026, 12, 27, 10);

void main() {
  setUp(() {
    RepoRegistry.register<Habit>(InMemoryRepo<Habit>(Habit.fromJson));
    RepoRegistry.register<HabitLog>(InMemoryRepo<HabitLog>(HabitLog.fromJson));
    RepoRegistry.register<JournalEntry>(InMemoryRepo<JournalEntry>(JournalEntry.fromJson));
    RepoRegistry.register<Activity>(InMemoryRepo<Activity>(Activity.fromJson));
    RepoRegistry.register<Goal>(InMemoryRepo<Goal>(Goal.fromJson));
    RepoRegistry.register<UserSettings>(InMemoryRepo<UserSettings>(UserSettings.fromJson));
  });

  testWidgets('year shows the twelve months', (tester) async {
    await tester.pumpWidget(_app(const YearPage(clock: _clock)));
    await tester.pumpAndSettle();
    for (final month in HabitsStrings.months) {
      expect(find.text(month), findsOneWidget);
    }
    expect(find.text(HabitsStrings.noPct), findsNWidgets(12));
  });

  testWidgets('review lowers the weak habit and keeps one mood per day', (tester) async {
    final habit = await repoOf<Habit>().upsert(Habit.create(title: 'رياضة', startDate: '2026-12-01'));
    for (final date in ['2026-12-22', '2026-12-23']) {
      await repoOf<HabitLog>().upsert(HabitLog.create(habitId: habit.id, date: date, value: 1));
    }
    await tester.pumpWidget(_app(const ReviewPage(clock: _clock)));
    await tester.pumpAndSettle();

    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap(HabitsStrings.moods[4]!);
    await tap(HabitsStrings.moods[5]!);
    final entry = (await repoOf<JournalEntry>().list()).single;
    expect(entry.mood, 5);
    expect(entry.entryDate, '2026-12-27');

    await tap(HabitsStrings.lowerTo(1));
    await tap(HabitsStrings.lowerConfirm);
    final saved = (await repoOf<Habit>().list()).single;
    expect(saved.freq, 'weekly');
    expect(saved.weeklyCount, 1);
  });

  testWidgets('week stats counts done activities', (tester) async {
    await repoOf<Activity>().upsert(Activity.create(
      title: 'قراءة',
      domain: GoalDomain.reading,
      startedAt: DateTime(2026, 12, 27, 9),
      durationMin: 90,
    ));
    await tester.pumpWidget(_app(const WeekStatsPage(clock: _clock)));
    await tester.pumpAndSettle();
    expect(find.text(HabitsStrings.duration(90)), findsWidgets);
    expect(find.text(GoalDomain.reading.labelAr), findsOneWidget);
  });
}
