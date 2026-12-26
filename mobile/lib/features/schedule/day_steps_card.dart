// OWNER: Member 4. Today's steps and "أنجزت X من Y" (contracts/today_v2.md §2).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

  /// Screen 17: time, state circle, title, state word.
  Widget _stepRow(DayStep step) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final light = theme.brightness == Brightness.light;
    // an unrecorded past step keeps the empty space: no icon and no word
    Widget? mark;
    String? label;
    String? spoken;
    switch (step.status) {
      case DayStepStatus.done:
        mark = _circle(fill: kBrand, border: kBrand, child: const Icon(Icons.check, size: 14, color: Colors.white));
        label = ScheduleStrings.stepDone;
        break;
      case DayStepStatus.now:
        mark = _circle(fill: kBrandLight, border: kBrand, child: const Icon(Icons.circle, size: 8, color: kBrand));
        label = ScheduleStrings.stepNow;
        break;
      case DayStepStatus.upcoming:
        mark = _circle(fill: Colors.transparent, border: kLine);
        spoken = ScheduleStrings.stepUpcoming; // the empty circle says it on screen
        break;
      case DayStepStatus.skipped:
        mark = _circle(fill: light ? kFill : Colors.transparent, border: kLine, child: Icon(Icons.remove, size: 14, color: muted));
        label = ScheduleStrings.stepSkipped;
        break;
      case DayStepStatus.unrecorded:
        break;
    }
    final small = TextStyle(fontSize: 12, color: muted);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: Row(children: [
        SizedBox(width: 44, child: Text(_hhmm(step.start), style: small)),
        const SizedBox(width: 8),
        SizedBox(width: 28, child: Center(child: mark == null ? null : Semantics(label: spoken, child: mark))),
        const SizedBox(width: 8),
        Expanded(child: Text(step.title, style: TextStyle(fontSize: 14, fontWeight: step.status == DayStepStatus.now ? FontWeight.w700 : FontWeight.w400))),
        if (label != null) Text(label, style: small),
      ]),
    );
  }

  Widget _circle({required Color fill, required Color border, Widget? child}) => Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: fill, border: Border.all(color: border, width: 2)),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final now = DateTime.now();
    if (toIsoDate(now) != toIsoDate(plan.date)) return const SizedBox.shrink(); // the day changed while open

    final events = ref.watch(eventsProvider).valueOrNull ?? const <CalEvent>[];
    final steps = daySteps(date: plan.date, blocks: plan.blocks, events: events, now: now);
    if (steps.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text(ScheduleStrings.stepsTitle, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: theme.colorScheme.onSurfaceVariant, minimumSize: const Size(44, 44), textStyle: const TextStyle(fontSize: 12)),
              onPressed: () => context.go('/routines'),
              child: const Text(ScheduleStrings.stepsAll),
            ),
          ]),
          for (final s in steps) _stepRow(s),
        ]),
      ),
    );
  }
}

/// «أنجزت X من Y» and its bar, under the day's name (screen 17).
class DayProgressBar extends ConsumerWidget {
  const DayProgressBar({super.key, required this.plan});
  final DayPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final iso = toIsoDate(plan.date);
    if (toIsoDate(now) != iso) return const SizedBox.shrink();

    final events = ref.watch(eventsProvider).valueOrNull ?? const <CalEvent>[];
    final steps = daySteps(date: plan.date, blocks: plan.blocks, events: events, now: now);
    final ideas = ref.watch(scheduleIdeasProvider).valueOrNull ?? const <Idea>[];
    final tasks = [for (final i in ideas) if (i.deletedAt == null && i.kind == IdeaKind.task) i];
    final progress = ref.watch(dayProgressProvider)?.call([for (final s in steps) s.status.name], tasks, iso);
    if (progress == null || progress.total <= 0) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          ScheduleStrings.progress(progress.done, progress.total),
          textAlign: TextAlign.end,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress.done / progress.total,
            minHeight: 8,
            color: theme.colorScheme.primary,
            backgroundColor: light ? kTrack : theme.colorScheme.surfaceContainerHighest,
          ),
        ),
      ]),
    );
  }
}
