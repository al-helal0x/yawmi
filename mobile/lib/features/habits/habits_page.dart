// OWNER: Member 5 (round L). «عاداتي»: the current week per habit and this month's percentage.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'habit_form.dart';
import 'habit_logic.dart';
import 'habit_value_dialog.dart';
import 'habits_data.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';

class HabitsPage extends ConsumerStatefulWidget {
  const HabitsPage({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<HabitsPage> createState() => _HabitsPageState();
}

class _HabitsPageState extends ConsumerState<HabitsPage> with WidgetsBindingObserver, RefreshOnResume<HabitsPage> {
  @override
  Widget build(BuildContext context) {
    final habits = ref.watch(habitsProvider);
    final logs = ref.watch(habitLogsProvider);
    final weekStart = ref.watch(effectiveSettingsProvider).weekStartDay;

    Widget body;
    if (habits.hasError || logs.hasError) {
      body = Center(child: Text('${habits.error ?? logs.error}'));
    } else if (!habits.hasValue || !logs.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = _content(context, listedHabits(habits.requireValue), logs.requireValue, weekStart);
    }
    return Scaffold(body: SafeArea(child: body));
  }

  Widget _content(BuildContext context, List<Habit> habits, List<HabitLog> logs, int weekStart) {
    final theme = Theme.of(context);
    final muted = TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant);
    final now = widget.clock();
    final today = DateTime.utc(now.year, now.month, now.day);
    final days = weekDays(today, weekStart);
    final monthFrom = toIsoDate(DateTime.utc(today.year, today.month, 1));
    final monthTo = toIsoDate(DateTime.utc(today.year, today.month + 1, 0));
    final nextOrder = habits.isEmpty ? 0 : habits.last.sortOrder + 1;

    void add() => openHabitForm(context, sortOrder: nextOrder, today: toIsoDate(today));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          if (Navigator.of(context).canPop()) const BackButton(),
          const Expanded(
            child: Text(HabitsStrings.title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: add,
            child: const Text(HabitsStrings.addShort),
          ),
        ]),
        const SizedBox(height: 10),
        if (habits.isEmpty) ...[
          const SizedBox(height: 48),
          const Text(HabitsStrings.emptyTitle, textAlign: TextAlign.center, style: TextStyle(fontSize: 15)),
          const SizedBox(height: 4),
          Text(HabitsStrings.emptyHint, textAlign: TextAlign.center, style: muted),
        ] else ...[
          Text(weekRangeLabel(days), style: muted),
          const SizedBox(height: 10),
          // Same side insets as the cards, so each letter sits above its column.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              for (final d in days)
                Expanded(child: Text(HabitsStrings.dayLetters[d.weekday - 1], textAlign: TextAlign.center, style: muted)),
            ]),
          ),
          const SizedBox(height: 10),
          for (final habit in habits)
            _HabitCard(
              key: ValueKey(habit.id),
              habit: habit,
              logs: logs,
              days: days,
              today: today,
              monthPct: habitPeriod(habit, logs, monthFrom, monthTo, toIsoDate(today), weekStart).pct,
              onOpen: () => context.push('/habits/${habit.id}'),
            ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            onPressed: () => context.push('/habits/month'),
            child: const Text(HabitsStrings.showMonth),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
          for (final link in const [
            (path: '/habits/routines', label: HabitsStrings.routines),
            (path: '/habits/year', label: HabitsStrings.yearLink),
            (path: '/habits/review', label: HabitsStrings.reviewTitle),
            (path: '/habits/week-stats', label: HabitsStrings.statsLink),
          ])
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => context.push(link.path),
              child: Text(link.label),
            ),
        ]),
      ],
    );
  }
}

class _HabitCard extends StatelessWidget {
  const _HabitCard({
    super.key,
    required this.habit,
    required this.logs,
    required this.days,
    required this.today,
    required this.monthPct,
    required this.onOpen,
  });

  final Habit habit;
  final List<HabitLog> logs;
  final List<DateTime> days;
  final DateTime today;
  final int? monthPct;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    final color = habitColor(habit.color);
    final pct = monthPct;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(children: [
          InkWell(
            onTap: onOpen,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(children: [
                Expanded(
                  child: Text(habit.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                Text(pct == null ? HabitsStrings.noPct : HabitsStrings.monthPct(pct), style: muted),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, size: 20, color: cs.onSurfaceVariant),
              ]),
            ),
          ),
          Row(children: [for (final d in days) Expanded(child: _day(context, d, color))]),
        ]),
      ),
    );
  }

  Widget _day(BuildContext context, DateTime d, Color color) {
    final cs = Theme.of(context).colorScheme;
    final date = toIsoDate(d);
    final value = governingLog(logs, habit.id, date)?.value ?? 0;
    // Nothing is marked before start_date or ahead of today.
    final open = !d.isAfter(today) && date.compareTo(habit.startDate) >= 0;
    final done = open && value >= habit.target;

    Widget? mark;
    if (done) {
      mark = const Icon(Icons.check, size: 18, color: Colors.white);
    } else if (open && value > 0) {
      mark = FittedBox(child: Text('$value', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)));
    }

    return Semantics(
      button: true,
      enabled: open,
      toggled: done,
      label: '${habit.title} ${d.day}',
      child: InkWell(
        key: ValueKey('day-${habit.id}-$date'),
        onTap: open ? () => tapHabit(context, habit, date, value) : null,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: done ? color : (open ? null : cs.outlineVariant.withAlpha(60)),
                borderRadius: BorderRadius.circular(8),
                border: done || !open ? null : Border.all(color: cs.outlineVariant, width: 2),
              ),
              child: mark,
            ),
          ),
        ),
      ),
    );
  }
}
