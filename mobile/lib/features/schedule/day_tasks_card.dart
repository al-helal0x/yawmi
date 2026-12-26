// OWNER: Member 4. The tasks card of the today page: «اليوم» · «غداً» · «يوم آخر» (contracts/today_v2.md §4).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/theme.dart';
import '../../shared/time_utils.dart';
import '../ideas/idea_reminders.dart' show syncIdeaPrayerReminder; // Member 5 owns the reminders; we only call it
import 'day_switch.dart';
import 'day_tasks.dart';
import 'schedule_providers.dart';
import 'schedule_strings.dart';
import 'tasks_panel_logic.dart';

class DayTasksCard extends ConsumerStatefulWidget {
  const DayTasksCard({super.key, required this.dayTasks});
  final DayTasksFn dayTasks;

  @override
  ConsumerState<DayTasksCard> createState() => _DayTasksCardState();
}

class _DayTasksCardState extends ConsumerState<DayTasksCard> {
  static const _maxShown = 6;

  /// Null is «اليوم». Read it through [shownDay], which drops a day that is now in the past.
  DateTime? _picked;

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

  void _show(DateTime day) => setState(() => _picked = pickDay(day, DateTime.now()));

  /// Moves [days] from the day on screen.
  void _step(int days) => _show(addDays(shownDay(_picked, DateTime.now()), days));

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final shown = shownDay(_picked, now);
    final last = DateTime(now.year + 3, 12, 31);
    final d = await showDatePicker(
      context: context,
      initialDate: shown,
      firstDate: dateOnly(now),
      lastDate: shown.isAfter(last) ? shown : last,
    );
    if (d != null && mounted) _show(d);
  }

  void _newTask() {
    final now = DateTime.now();
    context.go(newTaskLocation(toIsoDate(shownDay(_picked, now)), toIsoDate(now)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ideas = ref.watch(scheduleIdeasProvider).valueOrNull ?? const <Idea>[];
    // The clock, not the page's date: the today page rebuilds the card every minute, past midnight too.
    final now = DateTime.now();
    final today = dateOnly(now);
    final shown = shownDay(_picked, now);
    final tab = dayTabOf(shown, now);
    final todayIso = toIsoDate(today);
    final rows = cardRows(
      [for (final i in ideas) if (isTask(i)) i],
      toIsoDate(shown),
      todayIso,
      dayTasks: widget.dayTasks,
      tasksOfDay: ref.watch(tasksOfDayProvider),
    );
    final light = theme.brightness == Brightness.light;
    final muted = theme.colorScheme.onSurfaceVariant;

    Widget tile(Idea i, {required bool checked, bool early = false}) {
      final marks = [
        if (!checked && isUrgent(i)) ScheduleStrings.taskUrgent,
        if (!checked && isDueByToday(i, todayIso)) ScheduleStrings.taskDue,
        if (checked) early ? ScheduleStrings.tasksDoneEarly : ScheduleStrings.done,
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

    /// One part of the «اليوم» · «غداً» · «يوم آخر» switch.
    Widget segment(String label, DayTab value, VoidCallback onTap) {
      final selected = tab == value;
      final radius = BorderRadius.circular(8);
      return Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? (light ? Colors.white : theme.colorScheme.surface) : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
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
            TextButton(key: const Key('day-task-new'), style: linkStyle, onPressed: _newTask, child: const Text(ScheduleStrings.tasksNew)),
          ]),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: light ? kTrack : theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(child: segment(ScheduleStrings.tasksTabToday, DayTab.today, () => _show(DateTime.now()))),
              const SizedBox(width: 4),
              Expanded(child: segment(ScheduleStrings.tasksTabTomorrow, DayTab.tomorrow, () => _show(addDays(DateTime.now(), 1)))),
              const SizedBox(width: 4),
              Expanded(child: segment(ScheduleStrings.tasksTabOther, DayTab.other, _pickDate)),
            ]),
          ),
          // Material mirrors the chevrons in RTL: `chevron_left` points right here, towards the earlier day.
          Row(children: [
            IconButton(
              key: const Key('day-task-prev'),
              tooltip: ScheduleStrings.tasksPrevDay,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: const Icon(Icons.chevron_left),
              onPressed: tab == DayTab.today ? null : () => _step(-1),
            ),
            Expanded(
              child: Text(
                ScheduleStrings.tasksDayLabel(shown, today),
                key: const Key('day-task-date'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: muted),
              ),
            ),
            IconButton(
              key: const Key('day-task-next'),
              tooltip: ScheduleStrings.tasksNextDay,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _step(1),
            ),
          ]),
          const SizedBox(height: 4),
          if (rows.open.isEmpty && rows.done.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text(ScheduleStrings.tasksTabEmpty)),
          for (final i in rows.open.take(_maxShown)) tile(i, checked: false),
          if (rows.open.length > _maxShown) Text(ScheduleStrings.tasksMore(rows.open.length - _maxShown), style: theme.textTheme.bodySmall),
          for (final d in rows.done) tile(d.task, checked: true, early: d.early),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(style: linkStyle, onPressed: () => context.go('/tasks'), child: const Text(ScheduleStrings.tasksAll)),
          ),
        ]),
      ),
    );
  }
}
