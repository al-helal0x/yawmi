// OWNER: Member 5 (round K). STUB (contracts/today_v2.md §4, §6): same signature, incomplete rules.
// Missing: ordering, the extra «today» ticks, `early`, days before today. Judged by test_vectors/day_tasks.json.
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

TasksOfDay tasksOfDay(List<Idea> tasks, String dayIso, String todayIso) {
  final onDay = [for (final t in tasks) if (t.deletedAt == null && taskDueIso(t) == dayIso) t];
  return TasksOfDay(
    open: [for (final t in onDay) if (isOpenTask(t)) t],
    done: [for (final t in onDay) if (isDoneTask(t)) DoneTask(task: t, early: false)],
  );
}
