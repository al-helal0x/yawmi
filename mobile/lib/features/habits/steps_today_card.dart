// OWNER: Member 5 (round M). The routine lists due today on «اليوم»: their counter and current step.
// The steps stay out of every habit figure and out of the page's own counter.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';
import 'routine_data.dart';
import 'step_logic.dart';

class StepsTodayCard extends ConsumerStatefulWidget {
  const StepsTodayCard({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<StepsTodayCard> createState() => _StepsTodayCardState();
}

class _StepsTodayCardState extends ConsumerState<StepsTodayCard>
    with WidgetsBindingObserver, RefreshOnResume<StepsTodayCard> {
  @override
  Widget build(BuildContext context) {
    final listRows = ref.watch(stepListsProvider).valueOrNull;
    final logs = ref.watch(stepLogsProvider).valueOrNull;
    // Still loading, or not readable: the rest of the page stays as it is.
    if (listRows == null || logs == null) return const SizedBox.shrink();

    final lists = listedRoutines(listRows);
    final today = toIsoDate(widget.clock());
    final due = [
      for (final list in lists)
        (list: list, day: routineDay(list, logs, today, null)),
    ].where((e) => e.day.due).toList();

    if (due.isEmpty) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          onPressed: () => context.push('/habits/routines'),
          child: Text(lists.isEmpty ? HabitsStrings.addRoutine : HabitsStrings.noRoutineToday),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(
              child: Text(HabitsStrings.routines, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              onPressed: () => context.push('/habits/routines'),
              child: const Text(HabitsStrings.openRoutines),
            ),
          ]),
          for (final e in due) _row(context, e.list, e.day),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, StepList list, RoutineDay day) {
    final muted = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);
    final current = stepItems(list).where((s) => s.id == day.current);
    return InkWell(
      key: ValueKey('routine-${list.id}'),
      onTap: () => context.push('/habits/routines/${list.id}'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(list.title),
              Text(
                current.isEmpty ? HabitsStrings.noStepLeft : HabitsStrings.currentStep(current.first.title),
                style: muted,
              ),
            ]),
          ),
          Text(HabitsStrings.stepsDone(day.done, day.total), style: muted),
        ]),
      ),
    );
  }
}
