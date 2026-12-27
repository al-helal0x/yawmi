// OWNER: Member 5 (round M). /habits/routines/:id: today's steps and this week (docs/design/habits/Routine).
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/theme.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'habits_providers.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';
import 'routine_data.dart';
import 'routine_form.dart';
import 'step_logic.dart';

class RoutinePage extends ConsumerStatefulWidget {
  const RoutinePage({super.key, required this.listId, this.clock = DateTime.now});
  final String listId;

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  ConsumerState<RoutinePage> createState() => _RoutinePageState();
}

class _RoutinePageState extends ConsumerState<RoutinePage>
    with WidgetsBindingObserver, RefreshOnResume<RoutinePage> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Keeps the remaining minutes current.
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lists = ref.watch(stepListsProvider);
    final logs = ref.watch(stepLogsProvider);
    final weekStart = ref.watch(effectiveSettingsProvider).weekStartDay;

    Widget body;
    if (lists.hasError || logs.hasError) {
      body = Center(child: Text('${lists.error ?? logs.error}'));
    } else if (!lists.hasValue || !logs.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final all = listedRoutines(lists.requireValue);
      final found = all.where((l) => l.id == widget.listId);
      body = found.isEmpty
          ? const Column(children: [
              HabitsHeader(title: HabitsStrings.routines),
              Padding(padding: EdgeInsets.all(32), child: Text(HabitsStrings.routineNotFound)),
            ])
          : _content(context, found.first, logs.requireValue, weekStart);
    }
    return Scaffold(body: SafeArea(child: body));
  }

  Widget _content(BuildContext context, StepList list, List<StepLog> logs, int weekStart) {
    final muted = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);
    final now = widget.clock();
    final today = toIsoDate(now);
    final clockText = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final day = routineDay(list, logs, today, clockText);
    final items = stepItems(list);
    final current = items.where((s) => s.id == day.current);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        HabitsHeader(title: list.title, actions: [
          TextButton(
            onPressed: () async {
              final deleted =
                  await openRoutineForm(context, list: list, sortOrder: list.sortOrder, today: today);
              if (deleted && context.mounted) Navigator.of(context).maybePop();
            },
            child: const Text(HabitsStrings.edit),
          ),
        ]),
        const SizedBox(height: 10),
        if (!day.due)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(HabitsStrings.notToday, style: muted))
        else if (current.isNotEmpty)
          _nowCard(list, current.first, today, day.leftMin),
        HabitsSection(
          title: HabitsStrings.steps,
          note: day.due
              ? HabitsStrings.stepsSummary(day.done, day.total, shortTime(day.end))
              : null,
          child: Column(children: [
            for (var i = 0; i < items.length; i++)
              _stepRow(list, items[i], day.steps[i], day.due, today, muted),
          ]),
        ),
        _week(routineWeek(list, logs, today, weekStart), muted),
      ],
    );
  }

  Widget _nowCard(StepList list, StepItem step, String today, int? leftMin) {
    const white = TextStyle(color: Colors.white);
    return Card(
      color: kBrand,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(leftMin == null ? HabitsStrings.nextStep : HabitsStrings.minutesLeft(leftMin), style: white),
          const SizedBox(height: 4),
          Text(step.title, style: white.copyWith(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.white, foregroundColor: kBrand, minimumSize: const Size(44, 44)),
                onPressed: () => setStepState(list.id, step.id, today, 'done'),
                child: const Text(HabitsStrings.stepDone),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white),
                    minimumSize: const Size(44, 44)),
                onPressed: () => setStepState(list.id, step.id, today, 'skipped'),
                child: const Text(HabitsStrings.stepSkip),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _stepRow(StepList list, StepItem step, StepRow row, bool due, String today, TextStyle muted) {
    final state = due ? row.state : 'none';
    return ConstrainedBox(
      key: ValueKey('step-${step.id}'),
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(children: [
        SizedBox(width: 44, child: Text(shortTime(row.at), style: muted)),
        SizedBox(width: 28, child: state == 'done' ? const Icon(Icons.check, size: 18, color: kBrand) : null),
        Expanded(child: Text(step.title)),
        if (state == 'skipped') Text('${HabitsStrings.stepSkipped} · ', style: muted),
        Text(HabitsStrings.shortMinutes(step.minutes), style: muted),
        if (state != 'none')
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => setStepState(list.id, step.id, today, 'none'),
            child: const Text(HabitsStrings.undo),
          ),
      ]),
    );
  }

  Widget _week(List<RoutineWeekDay> week, TextStyle muted) {
    if (week.isEmpty) return const SizedBox.shrink();
    return HabitsSection(
      title: HabitsStrings.thisWeek,
      note: HabitsStrings.doneSteps,
      child: Row(children: [
        for (final d in week)
          Expanded(
            child: Column(children: [
              Container(
                width: 18,
                height: 60,
                alignment: Alignment.bottomCenter,
                color: kTrack,
                child: Container(height: d.total == 0 ? 0 : (60 * d.done ~/ d.total).toDouble(), color: kBrand),
              ),
              const SizedBox(height: 4),
              Text(HabitsStrings.shortDayNames[DateTime.parse(d.date).weekday - 1], style: muted),
              Text('${d.done}/${d.total}', style: muted),
            ]),
          ),
      ]),
    );
  }
}
