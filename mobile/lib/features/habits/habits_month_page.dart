// OWNER: Member 5 (round L). Month board: today / week / month, day by day, week by week, most steady.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/theme.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'habit_logic.dart';
import 'habits_data.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';

class HabitsMonthPage extends ConsumerStatefulWidget {
  const HabitsMonthPage({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<HabitsMonthPage> createState() => _HabitsMonthPageState();
}

class _HabitsMonthPageState extends ConsumerState<HabitsMonthPage>
    with WidgetsBindingObserver, RefreshOnResume<HabitsMonthPage> {
  /// Months back from the current one.
  int _back = 0;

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
    final now = widget.clock();
    final today = DateTime.utc(now.year, now.month, now.day);
    final todayIso = toIsoDate(today);
    final month = DateTime.utc(today.year, today.month - _back, 1);
    final last = DateTime.utc(month.year, month.month + 1, 0);
    HabitsTally tally(DateTime from, DateTime to) =>
        habitsPeriod(habits, logs, toIsoDate(from), toIsoDate(to), todayIso, weekStart);
    final whole = tally(month, last);
    final week = weekDays(today, weekStart);
    final shownDays = _back == 0 ? today.day : last.day;
    final titles = {for (final h in habits) h.id: h.title};

    return ListView(padding: const EdgeInsets.all(16), children: [
      HabitsHeader(title: '${HabitsStrings.months[month.month - 1]} ${month.year}'),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        TextButton(onPressed: () => setState(() => _back++), child: const Text(HabitsStrings.previousMonth)),
        TextButton(
          onPressed: _back > 0 ? () => setState(() => _back--) : null,
          child: const Text(HabitsStrings.nextMonth),
        ),
      ]),
      HabitsTiles(tiles: [
        // Today and this week belong to the current month only.
        if (_back == 0) ...[
          (
            value: HabitsStrings.percent(habitDayProgress(habits, logs, todayIso, weekStart).pct),
            label: HabitsStrings.today,
          ),
          (value: HabitsStrings.percent(tally(week.first, week.last).pct), label: HabitsStrings.week),
        ],
        (value: HabitsStrings.percent(whole.pct), label: HabitsStrings.month),
      ]),
      HabitsSection(
        title: HabitsStrings.everyDay,
        note: HabitsStrings.doneShare,
        child: _dailyBars([
          for (var day = 1; day <= shownDays; day++)
            habitDayProgress(habits, logs, toIsoDate(DateTime.utc(month.year, month.month, day)), weekStart).pct,
        ]),
      ),
      HabitsSection(
        title: HabitsStrings.weekByWeek,
        child: Column(children: [
          for (final w in monthWeeks(month, today, weekStart)) _weekRow('${w.from.day} – ${w.to.day}', tally(w.from, w.to).pct),
        ]),
      ),
      HabitsSection(
        title: HabitsStrings.mostSteady,
        child: Column(children: [
          if (whole.top.isEmpty) const Text(HabitsStrings.noData),
          for (var i = 0; i < whole.top.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text('${i + 1}. ${titles[whole.top[i].id] ?? ''}')),
                Text(HabitsStrings.percent(whole.top[i].pct), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
        ]),
      ),
    ]);
  }

  Widget _dailyBars(List<int?> values) => Column(children: [
        Semantics(
          label: HabitsStrings.dailyChartLabel,
          child: SizedBox(
            height: 80,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final pct in values)
                Expanded(
                  child: Container(
                    height: (pct ?? 0) * 0.78 + 2,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    color: (pct ?? 0) > 0 ? kBrand : kBrandMid,
                  ),
                ),
            ]),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('1', style: TextStyle(fontSize: 11)),
          Text('${values.length}', style: const TextStyle(fontSize: 11)),
        ]),
      ]);

  Widget _weekRow(String label, int? pct) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 60, child: Text(label, style: const TextStyle(fontSize: 12))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: (pct ?? 0) / 100, minHeight: 8),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(HabitsStrings.percent(pct),
                textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}
