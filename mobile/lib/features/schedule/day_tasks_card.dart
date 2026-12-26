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

    final light = theme.brightness == Brightness.light;
    final muted = theme.colorScheme.onSurfaceVariant;

    Widget tile(Idea i, {required bool checked}) {
      final marks = [
        if (!checked && isUrgent(i)) ScheduleStrings.taskUrgent,
        if (!checked && isDueByToday(i, todayIso)) ScheduleStrings.taskDue,
        if (checked) ScheduleStrings.done,
      ];
      return CheckboxListTile(
        key: ValueKey('day-task-${i.id}'),
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: theme.colorScheme.primary,
        value: checked,
        onChanged: (_) => _toggle(i),
        title: Text(i.title, style: TextStyle(fontSize: 14, color: checked ? muted : null, decoration: checked ? TextDecoration.lineThrough : null)),
        secondary: marks.isEmpty
            ? null
            : Text(marks.join(' · '), style: TextStyle(fontSize: 12, color: !checked && isUrgent(i) ? theme.colorScheme.error : muted)),
      );
    }

    /// One half of the «اليوم / غداً» switch.
    Widget segment(String label, bool tomorrow) {
      final selected = _tomorrow == tomorrow;
      final radius = BorderRadius.circular(8);
      return Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? (light ? Colors.white : theme.colorScheme.surface) : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () => setState(() => _tomorrow = tomorrow),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 52),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                widthFactor: 1,
                child: Text(label, style: TextStyle(fontSize: 13, color: selected ? theme.colorScheme.primary : muted, fontWeight: selected ? FontWeight.w700 : FontWeight.w400)),
              ),
            ),
          ),
        ),
      );
    }

    final linkStyle = TextButton.styleFrom(foregroundColor: muted, minimumSize: const Size(44, 44), textStyle: const TextStyle(fontSize: 12));

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text(ScheduleStrings.tasksCardTitle, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: light ? kTrack : theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                segment(ScheduleStrings.tasksTabToday, false),
                const SizedBox(width: 4),
                segment(ScheduleStrings.tasksTabTomorrow, true),
              ]),
            ),
            TextButton(key: const Key('day-task-new'), style: linkStyle, onPressed: () => context.go('/tasks?new=1'), child: const Text(ScheduleStrings.tasksNew)),
          ]),
          const SizedBox(height: 4),
          if (open.isEmpty && done.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text(ScheduleStrings.tasksTabEmpty)),
          for (final i in open.take(_maxShown)) tile(i, checked: false),
          if (open.length > _maxShown) Text(ScheduleStrings.tasksMore(open.length - _maxShown), style: theme.textTheme.bodySmall),
          for (final i in done) tile(i, checked: true),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(style: linkStyle, onPressed: () => context.go('/tasks'), child: const Text(ScheduleStrings.tasksAll)),
          ),
        ]),
      ),
    );
  }
}
