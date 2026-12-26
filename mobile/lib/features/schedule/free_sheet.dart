// OWNER: Member 4. The «ماذا أفعل؟» sheet (contracts/today_v2.md §5). The order and the limits come from `freeOptions`.
// «سأرتاح» writes nothing; a task or a goal starts the existing timer.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import '../goals/suggest_for_gap.dart'; // Member 5 owns the logic; we only call it
import '../quran/ward/quran_ward_providers.dart';
import '../settings/settings_providers.dart';
import 'day_tasks.dart';
import 'schedule_providers.dart';
import 'schedule_strings.dart';
import 'tasks_panel_logic.dart' show isTask;
import 'timer/timer_controller.dart';
import 'timer/timer_logic.dart';
import 'timer_strings.dart';

/// [minutes] = the free minutes shown on the button that opened the sheet.
Future<void> showFreeSheet(BuildContext context, {required int minutes}) async {
  final router = GoRouter.maybeOf(context);
  final route = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FreeSheet(minutes: minutes),
  );
  if (route != null) router?.go(route);
}

class _FreeSheet extends ConsumerStatefulWidget {
  const _FreeSheet({required this.minutes});
  final int minutes;

  @override
  ConsumerState<_FreeSheet> createState() => _FreeSheetState();
}

class _FreeSheetState extends ConsumerState<_FreeSheet> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _start(FreeOption option, Suggestion? goal) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      // a task has no duration: it runs as a free session; a goal runs for the minutes suggested for it
      await ref.read(timerControllerProvider.notifier).start(
            mode: goal == null ? TimerMode.free : TimerMode.minutes,
            title: option.title,
            plannedMin: goal?.minutes,
            goalId: goal?.goalId,
            domain: goal?.domain ?? GoalDomain.other,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dayTasks = ref.watch(dayTasksProvider);
    final freeOptions = ref.watch(freeOptionsProvider);
    if (dayTasks == null || freeOptions == null) return const SizedBox(height: 120);

    final now = DateTime.now();
    final todayIso = toIsoDate(now);
    final settings = ref.watch(effectiveSettingsProvider);
    final ideas = ref.watch(scheduleIdeasProvider).valueOrNull ?? const <Idea>[];
    final goals = ref.watch(scheduleGoalsProvider).valueOrNull ?? const <Goal>[];
    final activities = ref.watch(scheduleActivitiesProvider).valueOrNull ?? const <Activity>[];
    final ward = ref.watch(quranWardProvider(todayIso)).valueOrNull; // null while the ward is off
    final timer = ref.watch(timerControllerProvider);
    final canStart = !_busy && timer.loaded && timer.session == null;

    final lists = dayTasks([for (final i in ideas) if (isTask(i)) i], todayIso);
    final suggestions = suggestForGap(
      gapMin: widget.minutes,
      goals: [for (final g in goals) if (g.active && g.deletedAt == null) g],
      activities: activities,
      weekStart: weekStartFor(DateTime(now.year, now.month, now.day), settings.weekStartDay),
      now: now,
    );
    final options = freeOptions(
      minutes: widget.minutes,
      today: lists.today,
      tomorrow: lists.tomorrow,
      quranRemaining: ward == null ? 0 : [...ward.near, ...ward.block, ...ward.prompts].where((w) => !w.done).length,
      gapSuggestions: suggestions,
    );

    Widget tile(FreeOption o) {
      final goal = o.kind == 'goal' ? suggestions.where((s) => s.goalId == o.id).firstOrNull : null;
      IconData icon = Icons.self_improvement;
      String? subtitle;
      VoidCallback? onTap = () => Navigator.of(context).pop();
      if (o.kind == 'task') {
        icon = Icons.check_box_outline_blank;
        subtitle = lists.tomorrow.any((i) => i.id == o.id) ? ScheduleStrings.freeTaskTomorrow : ScheduleStrings.freeTaskToday;
        onTap = canStart ? () => _start(o, null) : null;
      } else if (o.kind == 'goal') {
        icon = Icons.flag_outlined;
        subtitle = goal == null ? null : ScheduleStrings.duration2(goal.minutes);
        onTap = canStart ? () => _start(o, goal) : null;
      } else if (o.kind == 'quran') {
        icon = Icons.auto_stories_outlined;
        onTap = () => Navigator.of(context).pop(ward != null && ward.hasSegments ? '/quran/today' : '/quran');
      }
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(o.title),
        subtitle: subtitle == null ? null : Text(subtitle),
        enabled: onTap != null,
        onTap: onTap,
      );
    }

    return ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
      Text(ScheduleStrings.freeSheetTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
      if (timer.session != null) const Padding(padding: EdgeInsets.only(top: 4), child: Text(TimerStrings.busy)),
      if (_failed) const Text(ScheduleStrings.saveRetry),
      for (final o in options) tile(o),
    ]);
  }
}
