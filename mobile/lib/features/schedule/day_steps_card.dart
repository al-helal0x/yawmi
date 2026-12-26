// OWNER: Member 4. Today's steps and "أنجزت X من Y" (contracts/today_v2.md §2).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/theme.dart';
import '../../shared/time_utils.dart';
import 'day_steps.dart';
import 'now_and_next_view.dart' show untilNextMinute;
import 'schedule_providers.dart';
import 'schedule_strings.dart';

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class DayStepsCard extends ConsumerStatefulWidget {
  const DayStepsCard({super.key, required this.plan});
  final DayPlan plan;

  @override
  ConsumerState<DayStepsCard> createState() => _DayStepsCardState();
}

class _DayStepsCardState extends ConsumerState<DayStepsCard> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleTick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    setState(() {}); // timers may have been paused in the background
    _scheduleTick();
  }

  void _scheduleTick() {
    _timer?.cancel();
    _timer = Timer(untilNextMinute(DateTime.now()), () {
      if (!mounted) return;
      setState(() {});
      _scheduleTick();
    });
  }

  Widget _stepTile(DayStep step) {
    // an unrecorded past step keeps the empty space: no icon and no word
    IconData? icon;
    String? label;
    switch (step.status) {
      case DayStepStatus.done:
        icon = Icons.check_circle;
        label = ScheduleStrings.stepDone;
        break;
      case DayStepStatus.now:
        icon = Icons.play_circle_outline;
        label = ScheduleStrings.stepNow;
        break;
      case DayStepStatus.upcoming:
        icon = Icons.radio_button_unchecked;
        label = ScheduleStrings.stepUpcoming;
        break;
      case DayStepStatus.skipped:
        icon = Icons.redo;
        label = ScheduleStrings.stepSkipped;
        break;
      case DayStepStatus.unrecorded:
        break;
    }
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(width: 24, child: icon == null ? null : Icon(icon, size: 20, color: kBrand)),
      title: Text(step.title),
      subtitle: Text('${_hhmm(step.start)} – ${_hhmm(step.end)}'),
      trailing: label == null ? null : Text(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final now = DateTime.now();
    final iso = toIsoDate(plan.date);
    if (toIsoDate(now) != iso) return const SizedBox.shrink(); // the day changed while open

    final events = ref.watch(eventsProvider).valueOrNull ?? const <CalEvent>[];
    final steps = daySteps(date: plan.date, blocks: plan.blocks, events: events, now: now);
    final ideas = ref.watch(scheduleIdeasProvider).valueOrNull ?? const <Idea>[];
    final tasks = [for (final i in ideas) if (i.deletedAt == null && i.kind == IdeaKind.task) i];
    final progress = ref.watch(dayProgressProvider)?.call([for (final s in steps) s.status.name], tasks, iso);
    final showProgress = progress != null && progress.total > 0;
    if (steps.isEmpty && !showProgress) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(ScheduleStrings.stepsTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          if (showProgress) Text(ScheduleStrings.progress(progress.done, progress.total)),
          for (final s in steps) _stepTile(s),
        ]),
      ),
    );
  }
}
