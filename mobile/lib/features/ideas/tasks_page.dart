// OWNER: Member 5. Quick tasks screen (/tasks): title-only add field, open list (urgent first, then due/overdue,
// then newest), tick to toggle done/active, urgent toggle, optional due date, collapsible "done" section.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'idea_reminders.dart' show syncIdeaPrayerReminder;
import 'ideas_providers.dart';
import 'ideas_strings.dart';
import 'open_new.dart';
import 'task_form.dart';
import 'task_groups.dart';
import 'task_logic.dart';
import 'task_strings.dart';

class TasksPage extends ConsumerStatefulWidget {
  const TasksPage({super.key, this.openNew = false});

  /// From `?new=1`.
  final bool openNew;
  @override
  ConsumerState<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends ConsumerState<TasksPage> with OpenNewOnce<TasksPage> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  bool get wantsNew => widget.openNew;
  @override
  String get cleanLocation => '/tasks';

  /// The existing add form of this page is the field at the top: focus it and bring up the keyboard.
  @override
  Future<void> openNewForm() async => _focus.requestFocus();

  Future<void> _add() async {
    final t = newTask(_ctrl.text);
    if (t == null) return;
    _ctrl.clear();
    await repoOf<Idea>().upsert(t);
    if (mounted) _focus.requestFocus(); // ready for the next one
  }

  Future<void> _apply(Idea task, Map<String, dynamic> patch) async {
    final saved = await repoOf<Idea>().upsert(task.copyWithJson(patch));
    await syncIdeaPrayerReminder(saved); // done/cleared => cancels; otherwise reschedules the prayer-linked reminder
  }

  Future<void> _pickDue(Idea task) async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(task.remindDate ?? '') ?? now;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (d == null || !mounted) return;
    await _apply(task, setDuePatch(todayIsoOf(d)));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(tasksProvider);
    final cs = Theme.of(context).colorScheme;
    final today = todayIsoOf(DateTime.now());
    return Scaffold(
      appBar: AppBar(
        title: const Text(IdeasStrings.tasksTitle),
        actions: [
          IconButton(tooltip: TaskStrings.addMany, icon: const Icon(Icons.playlist_add), onPressed: () => showBatchTasksForm(context)),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: _ctrl,
            focusNode: _focus,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: IdeasStrings.tasksAddHint,
              isDense: true,
              border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              suffixIcon: IconButton(tooltip: IdeasStrings.tasksAdd, icon: const Icon(Icons.add_circle), color: cs.primary, onPressed: _add),
            ),
            onSubmitted: (_) {
              _add();
            },
          ),
        ),
        Expanded(
          child: async.when(
            skipLoadingOnReload: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (lists) {
              if (lists.open.isEmpty && lists.done.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.task_alt, size: 56, color: cs.outline),
                      const SizedBox(height: 12),
                      Text(IdeasStrings.tasksEmptyTitle, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      const Text(IdeasStrings.tasksEmptyHint, textAlign: TextAlign.center),
                    ]),
                  ),
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                children: [
                  if (lists.open.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Center(child: Text(IdeasStrings.tasksNoneOpen))),
                  // tasks without a group first; each named group has a collapsible header (ticking a header ticks nothing)
                  for (final g in groupTasks(lists.open))
                    if (g.name == null)
                      for (final t in g.tasks) _TaskTile(task: t, today: today, onApply: _apply, onPickDue: _pickDue)
                    else
                      ExpansionTile(
                        key: PageStorageKey<String>('task-group:${g.name}'),
                        initiallyExpanded: true,
                        tilePadding: EdgeInsets.zero,
                        title: Text('${g.name} ${TaskStrings.groupCount(g.tasks.length)}', style: Theme.of(context).textTheme.titleSmall),
                        children: [for (final t in g.tasks) _TaskTile(task: t, today: today, onApply: _apply, onPickDue: _pickDue)],
                      ),
                  if (lists.done.isNotEmpty)
                    ExpansionTile(
                      initiallyExpanded: false,
                      tilePadding: EdgeInsets.zero,
                      title: Text(IdeasStrings.tasksDoneCount(lists.done.length)),
                      children: [for (final t in lists.done) _TaskTile(task: t, today: today, onApply: _apply, onPickDue: _pickDue)],
                    ),
                ],
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.today, required this.onApply, required this.onPickDue});
  final Idea task;
  final String today;
  final Future<void> Function(Idea, Map<String, dynamic>) onApply;
  final Future<void> Function(Idea) onPickDue;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final done = isDoneTask(task);
    final urgent = isUrgent(task);
    final overdue = !done && isOverdue(task, today);
    final due = task.remindDate;
    final moment = taskMomentLabel(task);
    final before = taskBeforeLabel(task);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.only(start: 4, end: 4),
        leading: Checkbox(value: done, onChanged: (_) => onApply(task, toggleDonePatch(task))),
        title: Text(
          task.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            decoration: done ? TextDecoration.lineThrough : null,
            color: done ? cs.outline : null,
            fontWeight: urgent && !done ? FontWeight.bold : null,
          ),
        ),
        subtitle: (due == null && moment == null)
            ? null
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (due != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: InputChip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(Icons.event, size: 16, color: overdue ? cs.error : null),
                      label: Text(dueLabel(due, today), style: TextStyle(color: overdue ? cs.error : null, fontSize: 12)),
                      onPressed: done ? null : () => onPickDue(task),
                      onDeleted: done ? null : () => onApply(task, setDuePatch(null)),
                      deleteButtonTooltipMessage: IdeasStrings.taskClearDue,
                    ),
                  ),
                if (moment != null || before != null)
                  Text(
                    [if (moment != null) moment, if (before != null) '${TaskStrings.remindBefore}: $before'].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ]),
        onTap: () => context.push('/ideas/${task.id}'),
        trailing: done
            ? null
            : Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: urgent ? IdeasStrings.taskNotUrgent : IdeasStrings.taskUrgent,
                  icon: Icon(urgent ? Icons.priority_high : Icons.priority_high_outlined, color: urgent ? cs.error : null),
                  onPressed: () => onApply(task, toggleUrgentPatch(task)),
                ),
                if (due == null)
                  IconButton(tooltip: IdeasStrings.taskSetDue, icon: const Icon(Icons.event_outlined), onPressed: () => onPickDue(task)),
                IconButton(tooltip: TaskStrings.editMoment, icon: const Icon(Icons.alarm_add_outlined), onPressed: () => showTaskForm(context, task)),
              ]),
      ),
    );
  }
}
