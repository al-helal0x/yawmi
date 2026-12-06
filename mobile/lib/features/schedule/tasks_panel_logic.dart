// OWNER: Member 4. "Today's tasks" panel (phase 3 §8): tasks are `ideas` rows with kind='task'. Pure Dart.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';

/// Urgent = priority 3 (scale 0..3).
const int kUrgentPriority = 3;

bool isTask(Idea i) => i.deletedAt == null && i.kind == IdeaKind.task;
bool isOpenTask(Idea i) => isTask(i) && i.status == IdeaStatus.active;
bool isUrgent(Idea i) => i.priority >= kUrgentPriority;

/// Due today or overdue: `remind_date` ('YYYY-MM-DD') on or before [todayIso].
bool isDueByToday(Idea i, String todayIso) {
  final d = i.remindDate;
  return d != null && d.isNotEmpty && d.compareTo(todayIso) <= 0;
}

/// Open tasks: urgent first, then due today/overdue, then the rest. Inside each group: higher priority, earlier
/// due date, then oldest first (stable and deterministic).
List<Idea> orderOpenTasks(Iterable<Idea> ideas, DateTime today) {
  final todayIso = toIsoDate(today);
  int group(Idea i) => isUrgent(i) ? 0 : (isDueByToday(i, todayIso) ? 1 : 2);
  final open = ideas.where(isOpenTask).toList();
  open.sort((a, b) {
    final g = group(a).compareTo(group(b));
    if (g != 0) return g;
    final p = b.priority.compareTo(a.priority);
    if (p != 0) return p;
    final da = a.remindDate ?? '9999-12-31';
    final db = b.remindDate ?? '9999-12-31';
    final d = da.compareTo(db);
    if (d != 0) return d;
    return a.createdAt.compareTo(b.createdAt);
  });
  return open;
}

/// Tasks ticked today (so an accidental tick can be undone from the same panel).
List<Idea> doneToday(Iterable<Idea> ideas, DateTime today) {
  final iso = toIsoDate(today);
  final l = [for (final i in ideas) if (isTask(i) && i.status == IdeaStatus.done && toIsoDate(i.updatedAt.toLocal()) == iso) i];
  l.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  return l;
}

/// Quick add: title only, `kind='task'`, `status='active'`. Null for a blank title.
Idea? quickTask(String title) {
  final t = title.trim();
  if (t.isEmpty) return null;
  return Idea.create(title: t, kind: IdeaKind.task, status: IdeaStatus.active);
}

/// Tick / un-tick.
Map<String, dynamic> toggledStatusPatch(Idea i) => {'status': (i.status == IdeaStatus.done ? IdeaStatus.active : IdeaStatus.done).wire};
