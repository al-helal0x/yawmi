// OWNER: Member 5 (round L). «عاداتي» on the Today page (contracts/habits.md §4): the habits due today and their
// own counter. It does not touch the «أنجزت X من Y» counter of the page.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'habit_logic.dart';
import 'habit_value_dialog.dart';
import 'habits_data.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';

class HabitsTodaySection extends ConsumerStatefulWidget {
  const HabitsTodaySection({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<HabitsTodaySection> createState() => _HabitsTodaySectionState();
}

class _HabitsTodaySectionState extends ConsumerState<HabitsTodaySection>
    with WidgetsBindingObserver, RefreshOnResume<HabitsTodaySection> {
  @override
  Widget build(BuildContext context) {
    final habitRows = ref.watch(habitsProvider).valueOrNull;
    final logs = ref.watch(habitLogsProvider).valueOrNull;
    // Still loading, or not readable: the rest of the page stays as it is.
    if (habitRows == null || logs == null) return const SizedBox.shrink();

    final habits = listedHabits(habitRows);
    if (habits.isEmpty) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: () => context.push('/habits'),
          child: const Text(HabitsStrings.noneYet),
        ),
      );
    }

    final weekStart = ref.watch(effectiveSettingsProvider).weekStartDay;
    final now = widget.clock();
    final today = DateTime.utc(now.year, now.month, now.day);
    final todayIso = toIsoDate(today);
    final week = weekDays(today, weekStart);
    final from = toIsoDate(week.first);
    final to = toIsoDate(week.last);

    final day = habitDayProgress(habits, logs, todayIso, weekStart);
    final byId = {for (final h in habits) h.id: h};
    final due = [for (final item in day.items) (habit: byId[item.id]!, done: item.done)];
    final open = [for (final d in due) if (!d.done) d.habit.title];
    final weekPct = habitsPeriod(habits, logs, from, to, todayIso, weekStart).pct;
    final muted = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(
              child: Text(HabitsStrings.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => context.push('/habits'),
              child: const Text(HabitsStrings.openAll),
            ),
          ]),
          if (due.isEmpty)
            Text(HabitsStrings.noneDue, style: muted)
          else
            Text(HabitsStrings.dayCount(day.done, day.total), style: const TextStyle(fontWeight: FontWeight.w700)),
          if (open.isNotEmpty)
            Text(HabitsStrings.remaining(open.join('، ')),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
          if (weekPct != null) Text(HabitsStrings.weekShare(weekPct), style: muted),
          for (final d in due)
            _row(context, d.habit, d.done, todayIso, governingLog(logs, d.habit.id, todayIso)?.value ?? 0,
                habitPeriod(d.habit, logs, from, to, todayIso, weekStart), muted),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, Habit habit, bool done, String date, int value, Tally week, TextStyle muted) {
    final color = habitColor(habit.color);
    return Semantics(
      button: true,
      toggled: done,
      child: InkWell(
        key: ValueKey('today-${habit.id}'),
        onTap: () => tapHabit(context, habit, date, value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: done ? color : null,
                borderRadius: BorderRadius.circular(8),
                border: done ? null : Border.all(color: Theme.of(context).colorScheme.outlineVariant, width: 2),
              ),
              child: done ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(habit.title)),
            // Today's figure for count and minutes, then the week.
            if (habit.measure != 'check') ...[
              Text('$value/${habit.target}', textDirection: TextDirection.ltr, style: muted),
              const SizedBox(width: 10),
            ],
            if (week.expected > 0) Text(HabitsStrings.outOf(week.done, week.expected), style: muted),
          ]),
        ),
      ),
    );
  }
}
