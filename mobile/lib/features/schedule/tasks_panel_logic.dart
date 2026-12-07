// OWNER: Member 4. "Today's tasks" panel (phase 3 §8): tasks are `ideas` rows with kind='task'. Pure Dart.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';

/// Urgent = priority 3 (scale 0..3).
const int kUrgentPriority = 3;

bool isTask(Idea i) => i.deletedAt == null && i.kind == IdeaKind.task;
/// Open = `inbox` or `active` (a task made from the generic idea form starts as `inbox`); done/archived are not open.
bool isOpenTask(Idea i) => isTask(i) && (i.status == IdeaStatus.inbox || i.status == IdeaStatus.active);
bool isUrgent(Idea i) => i.priority >= kUrgentPriority;

/// Due today or overdue: `remind_date` ('YYYY-MM-DD') on or before [todayIso].
bool isDueByToday(Idea i, String todayIso) {
  final d = i.remindDate;
  return d != null && d.isNotEmpty && d.compareTo(todayIso) <= 0;
}

/// Rule K (contracts/test_vectors/tasks.json): open tasks in three groups — urgent (`priority >= 3`), then due today /
/// overdue (`remind_date <= today`), then the rest; inside each group the NEWEST `created_at` first (ties keep the
/// input order: Dart's sort is not stable, so the original index breaks them).
List<Idea> orderOpenTasks(Iterable<Idea> ideas, DateTime today) {
  final todayIso = toIsoDate(today);
  int group(Idea i) => isUrgent(i) ? 0 : (isDueByToday(i, todayIso) ? 1 : 2);
  final indexed = [for (final e in ideas.where(isOpenTask).indexed) e];
  indexed.sort((a, b) {
    final g = group(a.$2).compareTo(group(b.$2));
    if (g != 0) return g;
    final c = b.$2.createdAt.compareTo(a.$2.createdAt);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// The urgent open tasks, in the same order.
List<Idea> urgentOpenTasks(Iterable<Idea> ideas, DateTime today) => orderOpenTasks(ideas, today).where(isUrgent).toList();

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
