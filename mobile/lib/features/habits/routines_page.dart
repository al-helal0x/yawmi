// OWNER: Member 5 (round M). /habits/routines: the routine lists.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';
import 'routine_data.dart';
import 'routine_form.dart';
import 'step_logic.dart';

class RoutinesPage extends ConsumerStatefulWidget {
  const RoutinesPage({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<RoutinesPage> createState() => _RoutinesPageState();
}

class _RoutinesPageState extends ConsumerState<RoutinesPage>
    with WidgetsBindingObserver, RefreshOnResume<RoutinesPage> {
  @override
  Widget build(BuildContext context) {
    final lists = ref.watch(stepListsProvider);
    final logs = ref.watch(stepLogsProvider);

    Widget body;
    if (lists.hasError || logs.hasError) {
      body = Center(child: Text('${lists.error ?? logs.error}'));
    } else if (!lists.hasValue || !logs.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = _content(context, listedRoutines(lists.requireValue), logs.requireValue);
    }
    return Scaffold(body: SafeArea(child: body));
  }

  Widget _content(BuildContext context, List<StepList> lists, List<StepLog> logs) {
    final muted = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);
    final today = toIsoDate(widget.clock());
    final nextOrder = lists.isEmpty ? 0 : lists.last.sortOrder + 1;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        HabitsHeader(title: HabitsStrings.routines, actions: [
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => openRoutineForm(context, sortOrder: nextOrder, today: today),
            child: const Text(HabitsStrings.addRoutineShort),
          ),
        ]),
        const SizedBox(height: 10),
        if (lists.isEmpty) ...[
          const SizedBox(height: 48),
          const Text(HabitsStrings.noRoutines, textAlign: TextAlign.center, style: TextStyle(fontSize: 15)),
          const SizedBox(height: 4),
          Text(HabitsStrings.noRoutinesHint, textAlign: TextAlign.center, style: muted),
        ],
        for (final list in lists) _card(context, list, routineDay(list, logs, today, null), muted),
      ],
    );
  }

  Widget _card(BuildContext context, StepList list, RoutineDay day, TextStyle muted) => Card(
        key: ValueKey(list.id),
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          title: Text(list.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          subtitle: Text('${shortTime(list.startTime)} · ${HabitsStrings.stepCount(day.total)}', style: muted),
          trailing: day.due ? Text(HabitsStrings.todayCount(day.done, day.total), style: muted) : null,
          onTap: () => context.push('/habits/routines/${list.id}'),
        ),
      );
}
