// OWNER: Member 5 (round M). /habits/review: the weekly review (docs/design/habits/Review).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import '../journal/journal_providers.dart';
import '../settings/settings_providers.dart';
import 'habit_form.dart';
import 'habits_data.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';
import 'insights_logic.dart';
import 'review_data.dart';

class ReviewPage extends ConsumerStatefulWidget {
  const ReviewPage({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends ConsumerState<ReviewPage> with WidgetsBindingObserver, RefreshOnResume<ReviewPage> {
  @override
  Widget build(BuildContext context) {
    final habits = ref.watch(habitsProvider);
    final logs = ref.watch(habitLogsProvider);
    final journal = ref.watch(journalProvider);
    final weekStart = ref.watch(effectiveSettingsProvider).weekStartDay;

    return Scaffold(
      body: SafeArea(
        child: habitsBody([
          (hasValue: habits.hasValue, error: habits.error),
          (hasValue: logs.hasValue, error: logs.error),
          (hasValue: journal.hasValue, error: journal.error),
        ], () => _content(habits.requireValue, logs.requireValue, journal.requireValue, weekStart)),
      ),
    );
  }

  Widget _content(List<Habit> habits, List<HabitLog> logs, List<JournalEntry> journal, int weekStart) {
    final today = toIsoDate(widget.clock());
    final review = weekReview(habits, logs, today, weekStart);
    final days = weekDays(DateTime.parse('${review.from}T00:00:00Z'), weekStart);
    final byId = {for (final h in habits) h.id: h};
    final weak = review.weak;
    final mood = entryForDate(journal, today)?.mood;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        HabitsHeader(title: HabitsStrings.reviewTitle, actions: [
          TextButton(onPressed: () => closeHabitsPage(context), child: const Text(HabitsStrings.later)),
        ]),
        Text(HabitsStrings.percent(review.pct),
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
        Text(weekRangeLabel(days), textAlign: TextAlign.center),
        Text(
          review.expected == 0 ? HabitsStrings.emptyWeek : HabitsStrings.youDid(review.done, review.expected),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        if (review.good.isNotEmpty)
          HabitsSection(
            title: HabitsStrings.wentWell,
            child: Column(children: [for (final row in review.good) _row(byId[row.id]!, row)]),
          ),
        if (weak != null) _weak(byId[weak.id]!, weak, today),
        HabitsSection(
          title: HabitsStrings.howWasWeek,
          child: Wrap(spacing: 8, children: [
            for (final m in HabitsStrings.moods.entries)
              ChoiceChip(
                label: Text(m.value),
                selected: mood == m.key,
                onSelected: (_) => saveDayMood(today, m.key),
              ),
          ]),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => closeHabitsPage(context),
          child: const Text(HabitsStrings.startNewWeek),
        ),
      ]),
    );
  }

  Widget _row(Habit habit, ReviewRow row) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(habit.title)),
          Text(HabitsStrings.outOf(row.done, row.expected)),
        ]),
      );

  Widget _weak(Habit habit, ReviewRow row, String today) {
    final lower = row.lowerTo;
    return HabitsSection(
      title: HabitsStrings.betterPlace,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _row(habit, row),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
          onPressed: () => openHabitForm(context, habit: habit, sortOrder: habit.sortOrder, today: today),
          child: const Text(HabitsStrings.moveToMorning),
        ),
        if (lower != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            onPressed: () => _confirmLower(habit, lower),
            child: Text(HabitsStrings.lowerTo(lower)),
          ),
        ],
      ]),
    );
  }

  Future<void> _confirmLower(Habit habit, int times) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(HabitsStrings.lowerTo(times)),
        content: Text(HabitsStrings.lowerBody(times)),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text(HabitsStrings.cancel)),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: const Text(HabitsStrings.lowerConfirm)),
        ],
      ),
    );
    if (yes == true) await lowerHabit(habit, times);
  }
}
