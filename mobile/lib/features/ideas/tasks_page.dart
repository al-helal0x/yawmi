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
import 'notebook_card.dart';
import 'open_new.dart';
import 'task_form.dart';
import 'task_groups.dart';
import 'task_logic.dart';
import 'task_strings.dart';

class TasksPage extends ConsumerStatefulWidget {
  const TasksPage({super.key, this.openNew = false, this.newDate});

  /// From `?new=1`.
  final bool openNew;

  /// From `&date=D`, unchecked. Read only together with [openNew].
  final String? newDate;
  @override
  ConsumerState<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends ConsumerState<TasksPage> with OpenNewOnce<TasksPage> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  /// The due date of the tasks added here, shown above the add field until removed. Kept in the state because the
  /// address is cleaned right after it is read.
  String? _newDate;

  @override
  void initState() {
    super.initState();
    _readNewDate();
  }

  @override
  void didUpdateWidget(TasksPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _readNewDate();
  }

  /// A new `?new=1` request replaces the date (one without `date` clears it).
  void _readNewDate() {
    if (widget.openNew) _newDate = newTaskDate(widget.newDate, todayIsoOf(DateTime.now()));
  }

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
    // checked again: the day may have changed since the page was opened
    final t = newTask(_ctrl.text, remindDate: newTaskDate(_newDate, todayIsoOf(DateTime.now())));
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
    final newDate = newTaskDate(_newDate, today);
    // no AppBar: the section has one title, above the tabs (contracts/visual_style.md)
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          // this page can also be pushed from the ideas page
          if (Navigator.of(context).canPop()) const Align(alignment: AlignmentDirectional.centerStart, child: BackButton()),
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                children: [
                  if (lists.open.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Center(child: Text(IdeasStrings.tasksNoneOpen))),
                  // tasks without a group first; each named group has a collapsible header (ticking a header ticks nothing)
                  for (final g in groupTasks(lists.open))
                    if (g.name == null)
                      for (final t in g.tasks) _TaskTile(task: t, today: today, onApply: _apply, onPickDue: _pickDue)
                    else
                      ExpansionTile(
                        shape: const Border(),
                        collapsedShape: const Border(),
                        key: PageStorageKey<String>('task-group:${g.name}'),
                        initiallyExpanded: true,
                        tilePadding: EdgeInsets.zero,
                        title: Text('${g.name} ${TaskStrings.groupCount(g.tasks.length)}', style: Theme.of(context).textTheme.titleSmall),
                        children: [for (final t in g.tasks) _TaskTile(task: t, today: today, onApply: _apply, onPickDue: _pickDue)],
                      ),
                  if (lists.done.isNotEmpty)
                    ExpansionTile(
                      shape: const Border(),
                      collapsedShape: const Border(),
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
        if (newDate != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: InputChip(
                key: const Key('task-new-date'),
                avatar: const Icon(Icons.event, size: 18),
                label: Text('${IdeasStrings.taskDue}: ${dueLabel(newDate, today)}'),
                deleteButtonTooltipMessage: IdeasStrings.taskClearDue,
                onDeleted: () => setState(() => _newDate = null),
              ),
            ),
          ),
        // below the list, so that the cards start right under the tabs
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                focusNode: _focus,
                textInputAction: TextInputAction.done,
                decoration: notebookInput(
                  context,
                  hint: IdeasStrings.tasksAddHint,
                  suffixIcon: IconButton(tooltip: IdeasStrings.tasksAdd, icon: const Icon(Icons.add_circle), color: cs.primary, onPressed: _add),
                ),
                onSubmitted: (_) {
                  _add();
                },
              ),
            ),
            IconButton(tooltip: TaskStrings.addMany, icon: const Icon(Icons.playlist_add), onPressed: () => showBatchTasksForm(context, dateIso: newDate)),
          ]),
        ),
        ]),
      ),
    );
  }
}

enum _TaskAction { urgent, due, clearDue, moment }

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.today, required this.onApply, required this.onPickDue});
  final Idea task;
  final String today;
  final Future<void> Function(Idea, Map<String, dynamic>) onApply;
  final Future<void> Function(Idea) onPickDue;

  void _run(BuildContext context, _TaskAction action) {
    switch (action) {
      case _TaskAction.urgent:
        onApply(task, toggleUrgentPatch(task));
      case _TaskAction.due:
        onPickDue(task);
      case _TaskAction.clearDue:
        onApply(task, setDuePatch(null));
      case _TaskAction.moment:
        showTaskForm(context, task);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final done = isDoneTask(task);
    final urgent = isUrgent(task);
    final overdue = !done && isOverdue(task, today);
    final due = task.remindDate;
    final moment = taskMomentLabel(task);
    final before = taskBeforeLabel(task);
    final parts = <InlineSpan>[
      if (urgent && !done) const TextSpan(text: IdeasStrings.taskUrgent),
      if (due != null) TextSpan(text: dueLabel(due, today), style: overdue ? TextStyle(color: cs.error) : null),
      if (moment != null) TextSpan(text: moment),
      if (before != null) TextSpan(text: '${TaskStrings.remindBefore}: $before'),
    ];
    if (due == null && moment == null && !urgent) parts.add(const TextSpan(text: IdeasStrings.taskNoDue));
    return NotebookCard(
      onTap: () => context.push('/ideas/${task.id}'),
      title: Text(
        task.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(decoration: done ? TextDecoration.lineThrough : null, color: done ? cs.outline : null),
      ),
      subtitle: parts.isEmpty
          ? null
          : Text.rich(TextSpan(children: [
              for (var i = 0; i < parts.length; i++) ...[if (i > 0) const TextSpan(text: ' · '), parts[i]],
            ])),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Checkbox(value: done, onChanged: (_) => onApply(task, toggleDonePatch(task))),
        if (!done)
          PopupMenuButton<_TaskAction>(
            tooltip: TaskStrings.options,
            icon: Icon(Icons.more_vert, color: cs.onSurfaceVariant),
            onSelected: (a) => _run(context, a),
            itemBuilder: (_) => [
              PopupMenuItem(value: _TaskAction.urgent, child: Text(urgent ? IdeasStrings.taskNotUrgent : IdeasStrings.taskUrgent)),
              PopupMenuItem(value: _TaskAction.due, child: Text(due == null ? IdeasStrings.taskSetDue : IdeasStrings.taskDue)),
              if (due != null) const PopupMenuItem(value: _TaskAction.clearDue, child: Text(IdeasStrings.taskClearDue)),
              const PopupMenuItem(value: _TaskAction.moment, child: Text(TaskStrings.editMoment)),
            ],
          ),
      ]),
    );
  }
}
