// OWNER: Member 4. The tasks card of the today page: «اليوم / غداً» (contracts/today_v2.md §4).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/theme.dart';
import '../../shared/time_utils.dart';
import '../ideas/idea_reminders.dart' show syncIdeaPrayerReminder; // Member 5 owns the reminders; we only call it
import 'day_tasks.dart';
import 'schedule_providers.dart';
import 'schedule_strings.dart';
import 'tasks_panel_logic.dart';

class DayTasksCard extends ConsumerStatefulWidget {
  const DayTasksCard({super.key, required this.day, required this.dayTasks});
  final DateTime day;
  final DayTasksFn dayTasks;

  @override
  ConsumerState<DayTasksCard> createState() => _DayTasksCardState();
}

class _DayTasksCardState extends ConsumerState<DayTasksCard> {
  static const _maxShown = 6;
  bool _tomorrow = false;

  /// Ids being written: a second tap on the same row is ignored.
  final Set<String> _busy = {};

  Future<void> _toggle(Idea i) async {
    if (!_busy.add(i.id)) return;
    try {
      await toggleDayTask(repoOf<Idea>(), i, syncIdeaPrayerReminder);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(ScheduleStrings.saveRetry)));
    } finally {
      _busy.remove(i.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ideas = ref.watch(scheduleIdeasProvider).valueOrNull ?? const <Idea>[];
    final todayIso = toIsoDate(widget.day);
    final tomorrowIso = toIsoDate(DateTime(widget.day.year, widget.day.month, widget.day.day + 1));
    final lists = widget.dayTasks([for (final i in ideas) if (isTask(i)) i], todayIso);
    final open = _tomorrow ? lists.tomorrow : lists.today;
    final done = doneInTab(lists.doneToday, tomorrowTab: _tomorrow, tomorrowIso: tomorrowIso);

    Widget tile(Idea i, {required bool checked}) {
      final marks = [
        if (!checked && isUrgent(i)) ScheduleStrings.taskUrgent,
        if (!checked && isDueByToday(i, todayIso)) ScheduleStrings.taskDue,
      ];
      return CheckboxListTile(
        key: ValueKey('day-task-${i.id}'),
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: checked,
        onChanged: (_) => _toggle(i),
        title: Text(i.title, style: TextStyle(decoration: checked ? TextDecoration.lineThrough : null)),
        subtitle: marks.isEmpty
            ? null
            : Text(marks.join(' · '), style: TextStyle(color: isUrgent(i) ? theme.colorScheme.error : kBrand, fontSize: 12, fontWeight: FontWeight.w600)),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(ScheduleStrings.tasksCardTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            TextButton(onPressed: () => context.go('/tasks'), child: const Text(ScheduleStrings.tasksAll)),
          ]),
          Wrap(spacing: 8, children: [
            ChoiceChip(label: const Text(ScheduleStrings.tasksTabToday), selected: !_tomorrow, onSelected: (_) => setState(() => _tomorrow = false)),
            ChoiceChip(label: const Text(ScheduleStrings.tasksTabTomorrow), selected: _tomorrow, onSelected: (_) => setState(() => _tomorrow = true)),
          ]),
          if (open.isEmpty && done.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text(ScheduleStrings.tasksTabEmpty)),
          for (final i in open.take(_maxShown)) tile(i, checked: false),
          if (open.length > _maxShown) Text(ScheduleStrings.tasksMore(open.length - _maxShown), style: theme.textTheme.bodySmall),
          for (final i in done) tile(i, checked: true),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(key: const Key('day-task-new'), onPressed: () => context.go('/tasks?new=1'), child: const Text(ScheduleStrings.tasksNew)),
          ),
        ]),
      ),
    );
  }
}
