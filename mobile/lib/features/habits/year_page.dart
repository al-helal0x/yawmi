// OWNER: Member 5 (round M). /habits/year: the twelve months of this year (docs/design/habits/Year).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';
import 'insights_logic.dart';

class YearPage extends ConsumerStatefulWidget {
  const YearPage({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<YearPage> createState() => _YearPageState();
}

class _YearPageState extends ConsumerState<YearPage> with WidgetsBindingObserver, RefreshOnResume<YearPage> {
  @override
  Widget build(BuildContext context) {
    final habits = ref.watch(habitsProvider);
    final logs = ref.watch(habitLogsProvider);
    final weekStart = ref.watch(effectiveSettingsProvider).weekStartDay;

    return Scaffold(
      body: SafeArea(
        child: habitsBody([
          (hasValue: habits.hasValue, error: habits.error),
          (hasValue: logs.hasValue, error: logs.error),
        ], () {
          final now = widget.clock();
          final data = habitsYear(habits.requireValue, logs.requireValue, now.year, toIsoDate(now), weekStart);
          final best = data.best;
          final span = data.span;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HabitsHeader(title: HabitsStrings.yearTitle(now.year)),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(children: [
                    for (var i = 0; i < data.months.length; i++)
                      HabitsBar(
                        label: HabitsStrings.months[i],
                        value: data.months[i] ?? 0,
                        max: 100,
                        figure: HabitsStrings.percent(data.months[i]),
                      ),
                  ]),
                ),
              ),
              if (best != null) ...[
                const SizedBox(height: 10),
                Text(HabitsStrings.bestMonth(HabitsStrings.months[best - 1]),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ],
              if (span != null)
                Text(HabitsStrings.yearSpan(
                  data.months[span[0] - 1]!,
                  HabitsStrings.months[span[0] - 1],
                  data.months[span[1] - 1]!,
                  HabitsStrings.months[span[1] - 1],
                )),
            ]),
          );
        }),
      ),
    );
  }
}
