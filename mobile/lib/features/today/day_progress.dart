// OWNER: Member 5. «أنجزت X من Y» (contracts/today_v2.md §2, §6). Pure Dart: no clock, no database.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../ideas/task_logic.dart';

/// One routine step of the day. The caller leaves prayer and commute blocks out (§2).
class DayStep {
  const DayStep({required this.status});
  final EventStatus status;
}

class DayProgress {
  const DayProgress({required this.done, required this.total});
  final int done;
  final int total;
}

/// The due date of a task: `remind_date`, else the local date of `remind_at`.
String? taskDueIso(Idea i) {
  final date = i.remindDate;
  if (date != null && date.isNotEmpty) return date;
  final at = i.remindAt;
  return at == null ? null : todayIsoOf(at.toLocal());
}

/// A done task has no completion field: its last update is when it was ticked
/// (the same rule as the tasks panel of the day page).
bool isDoneOn(Idea i, String todayIso) => isDoneTask(i) && todayIsoOf(i.updatedAt.toLocal()) == todayIso;

/// total = steps + open tasks due up to today + tasks done today (whatever their due date).
/// done = steps marked done + tasks done today. A skipped step counts in total only.
DayProgress dayProgress(List<DayStep> steps, List<Idea> tasks, String todayIso) {
  final stepsDone = steps.where((s) => s.status == EventStatus.done).length;
  var openDue = 0;
  var tasksDone = 0;
  for (final t in tasks) {
    if (isDoneOn(t, todayIso)) {
      tasksDone++;
    } else if (isOpenTask(t)) {
      final due = taskDueIso(t);
      if (due != null && due.compareTo(todayIso) <= 0) openDue++;
    }
  }
  return DayProgress(done: stepsDone + tasksDone, total: steps.length + openDue + tasksDone);
}
