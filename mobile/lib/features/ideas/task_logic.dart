// OWNER: Member 5. Quick tasks (contracts/phase3_routines.md §8): a task is an `ideas` row with kind='task'.
// open = status active, ticked = done, urgent = priority 3, optional due date = remind_date. Pure Dart (unit-tested).
import '../../shared/enums.dart';
import '../../shared/models/models.dart';

const int kUrgentPriority = 3;

bool isTask(Idea i) => i.kind == IdeaKind.task && i.deletedAt == null;

/// Open = `active`. A task still in `inbox` (created by the generic idea form) is also treated as open so it never
/// disappears: the Ideas list hides all tasks, and this screen is the only place they live.
bool isOpenTask(Idea i) => isTask(i) && (i.status == IdeaStatus.active || i.status == IdeaStatus.inbox);

bool isDoneTask(Idea i) => isTask(i) && i.status == IdeaStatus.done;

bool isUrgent(Idea i) => i.priority >= kUrgentPriority;

/// `remind_date` is 'YYYY-MM-DD', so plain string comparison orders dates correctly.
bool isDueOrOverdue(Idea i, String todayIso) => i.remindDate != null && i.remindDate!.compareTo(todayIso) <= 0;

bool isOverdue(Idea i, String todayIso) => i.remindDate != null && i.remindDate!.compareTo(todayIso) < 0;

/// The due date (`remind_date`) of a task after its exact reminder time is set to [at]: the local date of [at], so a
/// fixed-time task enters the "due today" sort. The reference at the reminder moment stays `remind_at`. Clearing the
/// time ([at] null) keeps [current] (a task's due date outlives its reminder time).
String? dueDateAfterRemindAt(DateTime? at, String? current) => at == null ? current : todayIsoOf(at.toLocal());

/// The `remind_date` a save from the detail page writes: a task keeps its date (set from the tasks screen or from a
/// prayer anchor), any other kind keeps it only with a prayer reminder. Never wipes a task's date.
String? remindDateOnSave({required bool isTaskKind, required bool hasPrayer, required String? current}) =>
    (hasPrayer || isTaskKind) ? current : null;

String todayIsoOf(DateTime now) =>
    '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

/// Rule K (contracts/test_vectors/tasks.json): three groups — urgent (`priority >= 3`), then due/overdue
/// (`remind_date <= today`), then the rest — and inside each group the newest `created_at` first (id keeps ties deterministic).
List<Idea> openTasks(List<Idea> all, String todayIso) {
  int group(Idea i) => isUrgent(i) ? 0 : (isDueOrOverdue(i, todayIso) ? 1 : 2);
  final out = all.where(isOpenTask).toList();
  out.sort((a, b) {
    final g = group(a).compareTo(group(b));
    if (g != 0) return g;
    final c = b.createdAt.compareTo(a.createdAt);
    return c != 0 ? c : a.id.compareTo(b.id);
  });
  return out;
}

/// Ticked tasks, most recently completed (updated) first.
List<Idea> doneTasks(List<Idea> all) {
  final out = all.where(isDoneTask).toList();
  out.sort((a, b) {
    final c = b.updatedAt.compareTo(a.updatedAt);
    return c != 0 ? c : a.id.compareTo(b.id);
  });
  return out;
}

/// Compact "today's tasks" list for the day view: the open tasks in the same order, capped at [limit].
List<Idea> todayTasks(List<Idea> all, String todayIso, {int limit = 5}) {
  final open = openTasks(all, todayIso);
  return open.length <= limit ? open : open.sublist(0, limit);
}

/// A task is born open (`active`); every other kind of idea starts in the inbox.
IdeaStatus initialStatusFor(IdeaKind kind) => kind == IdeaKind.task ? IdeaStatus.active : IdeaStatus.inbox;

/// Quick add = title only. null for a blank title.
Idea? newTask(String raw, {String? remindDate}) {
  final title = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (title.isEmpty) return null;
  return Idea.create(title: title, kind: IdeaKind.task, status: IdeaStatus.active, remindDate: remindDate);
}

/// `?date=` of the tasks page (contracts/today_v2.md §4): [raw] when it is a real 'YYYY-MM-DD' date that is not before
/// [todayIso], else null. The round trip rejects what `DateTime.parse` would roll over, such as 2027-02-30.
String? newTaskDate(String? raw, String todayIso) {
  if (raw == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)) return null;
  final d = DateTime.tryParse(raw);
  if (d == null || todayIsoOf(d) != raw) return null;
  return raw.compareTo(todayIso) < 0 ? null : raw;
}

// ---- patches applied with `Idea.copyWithJson` ----

/// Ticking sets `done`; un-ticking sets it back to `active`.
Map<String, dynamic> toggleDonePatch(Idea i) => {'status': i.status == IdeaStatus.done ? IdeaStatus.active.wire : IdeaStatus.done.wire};

/// Urgent = priority 3; un-marking returns to the normal priority 0.
Map<String, dynamic> toggleUrgentPatch(Idea i) => {'priority': isUrgent(i) ? 0 : kUrgentPriority};

/// Sets or clears the due date. Clearing it also drops the prayer anchor (a prayer reminder needs a date).
Map<String, dynamic> setDuePatch(String? dateIso) =>
    dateIso == null ? {'remind_date': null, 'remind_prayer': null, 'remind_offset_min': 0} : {'remind_date': dateIso};

/// Arabic due label: «اليوم» / «غداً» / «متأخرة يوم» / «متأخرة N أيام» / the ISO date.
String dueLabel(String dueIso, String todayIso) {
  final d = DateTime.tryParse(dueIso);
  final t = DateTime.tryParse(todayIso);
  if (d == null || t == null) return dueIso;
  final diff = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(t.year, t.month, t.day)).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'غداً';
  if (diff == -1) return 'متأخرة يوماً';
  if (diff < -1) return 'متأخرة ${-diff} أيام';
  return dueIso;
}
