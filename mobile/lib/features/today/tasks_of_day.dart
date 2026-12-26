// OWNER: Member 5 (round K). Tasks of a chosen day (contracts/today_v2.md §4, §6). Pure Dart: no clock, no database.
// Judged by test_vectors/day_tasks.json.
import '../../shared/models/models.dart';
import '../ideas/task_logic.dart';
import 'day_progress.dart';

class DoneTask {
  const DoneTask({required this.task, required this.early});
  final Idea task;
  final bool early;
}

class TasksOfDay {
  const TasksOfDay({required this.open, required this.done});
  final List<Idea> open;
  final List<DoneTask> done;
}

/// Urgent first, then the newest `created_at` (id breaks ties). Every task here is due on the same day, so this is the
/// order of the tasks page. [openTasks] is not used: it ranks a task dated by `remind_at` alone below the others.
int _compareOpen(Idea a, Idea b) {
  if (isUrgent(a) != isUrgent(b)) return isUrgent(a) ? -1 : 1;
  final c = b.createdAt.compareTo(a.createdAt);
  return c != 0 ? c : a.id.compareTo(b.id);
}

/// A day before [todayIso] has nothing. Today also lists the ticks made today on tasks dated earlier or not at all.
/// `early` = the task is dated [dayIso] and was ticked before it.
TasksOfDay tasksOfDay(List<Idea> tasks, String dayIso, String todayIso) {
  if (dayIso.compareTo(todayIso) < 0) return const TasksOfDay(open: <Idea>[], done: <DoneTask>[]);

  final open = <Idea>[
    for (final t in tasks)
      if (isOpenTask(t) && taskDueIso(t) == dayIso) t,
  ];
  open.sort(_compareOpen);

  final done = <DoneTask>[];
  for (final t in doneTasks(tasks)) {
    final due = taskDueIso(t);
    final onDay = due == dayIso;
    final extraToday = dayIso == todayIso && isDoneOn(t, todayIso) && (due == null || due.compareTo(todayIso) < 0);
    if (!onDay && !extraToday) continue;
    final early = onDay && todayIsoOf(t.updatedAt.toLocal()).compareTo(dayIso) < 0;
    done.add(DoneTask(task: t, early: early));
  }
  return TasksOfDay(open: open, done: done);
}
