// OWNER: Member 5. Grouping of the open tasks by `group_name` (contracts/phase4_field.md section 8). Pure Dart.
import '../../shared/models/models.dart';
import 'task_reminders.dart' show normalizeGroup;

class TaskGroup {
  const TaskGroup(this.name, this.tasks);

  /// Null = tasks without a group.
  final String? name;
  final List<Idea> tasks;
}

/// Groups [open] (already in display order) by group name: the tasks without a group first, then each named group in
/// the order of its first task. The order inside a group is kept. Ticking a group does nothing by itself.
List<TaskGroup> groupTasks(List<Idea> open) {
  final loose = <Idea>[];
  final names = <String>[];
  final byName = <String, List<Idea>>{};
  for (final t in open) {
    final g = normalizeGroup(t.groupName);
    if (g == null) {
      loose.add(t);
      continue;
    }
    if (!byName.containsKey(g)) {
      names.add(g);
      byName[g] = <Idea>[];
    }
    byName[g]!.add(t);
  }
  return [
    if (loose.isNotEmpty) TaskGroup(null, loose),
    for (final n in names) TaskGroup(n, byName[n]!),
  ];
}
