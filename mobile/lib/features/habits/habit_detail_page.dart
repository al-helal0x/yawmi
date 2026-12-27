// OWNER: Member 5 (round L). One habit: the month calendar (correct a past day), usual days, edit and delete.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'habit_form.dart';
import 'habit_logic.dart';
import 'habit_value_dialog.dart';
import 'habits_data.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';

class HabitDetailPage extends ConsumerStatefulWidget {
  const HabitDetailPage({super.key, required this.habitId, this.clock = DateTime.now});
  final String habitId;

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<HabitDetailPage> createState() => _HabitDetailPageState();
}

class _HabitDetailPageState extends ConsumerState<HabitDetailPage>
    with WidgetsBindingObserver, RefreshOnResume<HabitDetailPage> {
  /// Months back from the current one.
  int _back = 0;

  Future<void> _edit(Habit habit, String today) async {
    await openHabitForm(context, habit: habit, sortOrder: habit.sortOrder, today: today);
    final stillThere = (await repoOf<Habit>().list()).any((h) => h.id == habit.id);
    if (!stillThere && mounted) context.go('/habits');
  }

  /// `check` flips; `count` and `minutes` are typed.
  Future<void> _correct(Habit habit, String date, int current) async {
    if (habit.measure == 'check') {
      await changeHabitValue(habit.id, date, (value) => tappedValue(habit, value));
    } else {
      final typed = await askValue(context, habit, current);
      if (typed != null) await changeHabitValue(habit.id, date, (_) => typed);
    }
  }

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
      final found = listedHabits(habits.requireValue).where((h) => h.id == widget.habitId);
      body = found.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Column(children: [HabitsHeader(title: HabitsStrings.title), Text(HabitsStrings.notFound)]),
            )
          : _content(context, found.first, logs.requireValue, weekStart);
    }
    return Scaffold(body: SafeArea(child: body));
  }

  Widget _content(BuildContext context, Habit habit, List<HabitLog> logs, int weekStart) {
    final now = widget.clock();
    final today = DateTime.utc(now.year, now.month, now.day);
    final todayIso = toIsoDate(today);
    final month = DateTime.utc(today.year, today.month - _back, 1);
    final from = toIsoDate(month);
    final to = toIsoDate(DateTime.utc(month.year, month.month + 1, 0));
    final monthName = '${HabitsStrings.months[month.month - 1]} ${month.year}';
    final pct = habitPeriod(habit, logs, from, to, todayIso, weekStart).pct;
    final pattern = weekdayPattern(habit, logs, from, to, todayIso, weekStart);
    final time = habit.timeMode == 'prayer'
        ? habit.prayer?.labelAr
        : (habit.timeMode == 'time' ? habit.timeOfDay : null);

    return ListView(padding: const EdgeInsets.all(16), children: [
      HabitsHeader(title: habit.title, actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: () => _edit(habit, todayIso),
          child: const Text(HabitsStrings.edit),
        ),
      ]),
      const SizedBox(height: 10),
      HabitsTiles(tiles: [
        (value: HabitsStrings.percent(pct), label: _back == 0 ? HabitsStrings.thisMonth : HabitsStrings.month),
        (value: '${doneDaysIn(habit, logs, month, today)}', label: HabitsStrings.doneDays),
        if (time != null) (value: time, label: HabitsStrings.timeTile),
      ]),
      HabitsSection(
        title: monthName,
        note: HabitsStrings.tapToCorrect,
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(
              // Earlier months are open back to the one holding start_date.
              onPressed: from.compareTo(habit.startDate) > 0 ? () => setState(() => _back++) : null,
              child: const Text(HabitsStrings.previousMonth),
            ),
            TextButton(
              onPressed: _back > 0 ? () => setState(() => _back--) : null,
              child: const Text(HabitsStrings.nextMonth),
            ),
          ]),
          _calendar(context, habit, logs, month, today, weekStart),
        ]),
      ),
      if (pattern != null) HabitsSection(title: HabitsStrings.usualDays, child: _usual(habit, pattern, weekStart)),
      if (habit.goalId != null) _goal(habit.goalId!),
    ]);
  }

  Widget _calendar(BuildContext context, Habit habit, List<HabitLog> logs, DateTime month, DateTime today,
      int weekStart) {
    final cs = Theme.of(context).colorScheme;
    final blanks = (month.weekday - weekStart) % 7;
    final length = DateTime.utc(month.year, month.month + 1, 0).day;
    final cells = <Widget>[
      for (var i = 0; i < blanks; i++) const SizedBox(height: 44),
      for (var day = 1; day <= length; day++)
        _day(context, habit, logs, DateTime.utc(month.year, month.month, day), today),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox(height: 44));
    }
    return Column(children: [
      Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Text(
              HabitsStrings.shortDayNames[(weekStart - 1 + i) % 7],
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ),
      ]),
      for (var row = 0; row < cells.length; row += 7)
        Row(children: [for (final cell in cells.sublist(row, row + 7)) Expanded(child: cell)]),
    ]);
  }

  Widget _day(BuildContext context, Habit habit, List<HabitLog> logs, DateTime d, DateTime today) {
    final cs = Theme.of(context).colorScheme;
    final date = toIsoDate(d);
    final value = governingLog(logs, habit.id, date)?.value ?? 0;
    final open = !d.isAfter(today) && date.compareTo(habit.startDate) >= 0;
    final done = open && value >= habit.target;
    return Semantics(
      button: true,
      enabled: open,
      toggled: done,
      child: InkWell(
        key: ValueKey('cal-$date'),
        onTap: open ? () => _correct(habit, date, value) : null,
        child: Container(
          height: 40,
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: done ? habitColor(habit.color) : (open ? cs.outlineVariant.withAlpha(90) : null),
            borderRadius: BorderRadius.circular(8),
            border: d == today ? Border.all(color: cs.onSurface, width: 2) : null,
          ),
          child: Text(
            '${d.day}',
            style: TextStyle(fontSize: 13, color: done ? Colors.white : (open ? cs.onSurface : cs.onSurfaceVariant)),
          ),
        ),
      ),
    );
  }

  Widget _usual(Habit habit, Map<String, int?> pattern, int weekStart) =>
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(children: [
              FittedBox(
                child: Text(HabitsStrings.percent(pattern['${(weekStart - 1 + i) % 7 + 1}']),
                    style: const TextStyle(fontSize: 11)),
              ),
              Container(
                height: (pattern['${(weekStart - 1 + i) % 7 + 1}'] ?? 0) * 0.6 + 2,
                margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                color: habitColor(habit.color),
              ),
              Text(HabitsStrings.shortDayNames[(weekStart - 1 + i) % 7], style: const TextStyle(fontSize: 11)),
            ]),
          ),
      ]);

  /// The goal is a label only (contracts/habits.md §2).
  Widget _goal(String goalId) {
    final goals = ref.watch(habitGoalsProvider).valueOrNull ?? const <Goal>[];
    final found = goals.where((g) => g.id == goalId);
    if (found.isEmpty) return const SizedBox.shrink();
    return Text(HabitsStrings.linkedGoal(found.first.title), style: const TextStyle(fontSize: 13));
  }
}
