// OWNER: Member 5. «اليوم / غداً» (contracts/today_v2.md §4, §6). Pure Dart: no clock, no database.
import '../../shared/models/models.dart';
import '../ideas/task_logic.dart';
import 'day_progress.dart';

class DayTasks {
  const DayTasks({required this.today, required this.tomorrow, required this.doneToday});

  /// Open tasks due up to today, then the open tasks with no date.
  final List<Idea> today;

  /// Open tasks dated tomorrow.
  final List<Idea> tomorrow;

  /// Tasks ticked today, the latest first (so a tick can be undone from its row).
  final List<Idea> doneToday;
}

String _nextDayIso(String iso) {
  final d = DateTime.parse(iso);
  return todayIsoOf(DateTime.utc(d.year, d.month, d.day + 1));
}

/// Inside every list the order is that of the tasks page ([openTasks], [doneTasks]).
DayTasks dayTasks(List<Idea> tasks, String todayIso) {
  final tomorrowIso = _nextDayIso(todayIso);
  final due = <Idea>[];
  final undated = <Idea>[];
  final tomorrow = <Idea>[];
  for (final t in openTasks(tasks, todayIso)) {
    final date = taskDueIso(t);
    if (date == null) {
      undated.add(t);
    } else if (date.compareTo(todayIso) <= 0) {
      due.add(t);
    } else if (date == tomorrowIso) {
      tomorrow.add(t);
    }
  }
  return DayTasks(
    today: [...due, ...undated],
    tomorrow: tomorrow,
    doneToday: doneTasks(tasks).where((t) => isDoneOn(t, todayIso)).toList(),
  );
}
