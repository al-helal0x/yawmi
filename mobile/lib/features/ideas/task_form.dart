// OWNER: Member 5. The "when?" editor of a task (none / after a prayer / exact time / date only), "remind me before",
// the group field, the sheet that edits one task and the sheet that adds many tasks at once (contracts/phase4_field.md 8).
import 'package:flutter/material.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'idea_reminders.dart' show prayerReminderLabel, syncIdeaPrayerReminder;
import 'task_alarm_permission.dart';
import 'task_logic.dart' show todayIsoOf;
import 'task_moment.dart';
import 'task_reminders.dart' show kBeforeCount;
import 'task_strings.dart';

const List<PrayerName> _kTaskPrayers = [PrayerName.fajr, PrayerName.dhuhr, PrayerName.asr, PrayerName.maghrib, PrayerName.isha];

String _two(int n) => n.toString().padLeft(2, '0');

/// The "when?" + "remind me before" + "group" fields. The parent keeps the draft and receives every change.
class TaskMomentEditor extends StatefulWidget {
  const TaskMomentEditor({super.key, required this.draft, required this.onChanged});
  final TaskDraft draft;
  final ValueChanged<TaskDraft> onChanged;

  @override
  State<TaskMomentEditor> createState() => _TaskMomentEditorState();
}

class _TaskMomentEditorState extends State<TaskMomentEditor> {
  late final TextEditingController _offset = TextEditingController(text: '${widget.draft.offsetMin}');
  late final TextEditingController _group = TextEditingController(text: widget.draft.group ?? '');

  TaskDraft get _d => widget.draft;

  @override
  void dispose() {
    _offset.dispose();
    _group.dispose();
    super.dispose();
  }

  void _kind(TaskMomentKind k) {
    final t = DateTime.now().add(const Duration(days: 1));
    var next = _d.copyWith(kind: k);
    // a sensible start so the fields are never empty
    if ((k == TaskMomentKind.prayer || k == TaskMomentKind.date) && next.dateIso == null) next = next.copyWith(dateIso: todayIsoOf(t));
    widget.onChanged(next);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(_d.dateIso ?? '') ?? now;
    final d = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime(now.year, now.month, now.day)) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
    );
    if (d == null || !mounted) return;
    widget.onChanged(_d.copyWith(dateIso: todayIsoOf(d)));
  }

  Future<void> _pickAt() async {
    final now = DateTime.now();
    final initial = _d.at ?? now.add(const Duration(hours: 1));
    final d = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (t == null || !mounted) return;
    widget.onChanged(_d.copyWith(at: DateTime(d.year, d.month, d.day, t.hour, t.minute)));
  }

  static String _kindLabel(TaskMomentKind k) {
    switch (k) {
      case TaskMomentKind.none:
        return TaskStrings.whenNone;
      case TaskMomentKind.prayer:
        return TaskStrings.whenPrayer;
      case TaskMomentKind.at:
        return TaskStrings.whenAt;
      case TaskMomentKind.date:
        return TaskStrings.whenDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final dateText = d.dateIso ?? TaskStrings.pickDate;
    final atText = d.at == null ? TaskStrings.pickTime : '${todayIsoOf(d.at!)}  ${_two(d.at!.hour)}:${_two(d.at!.minute)}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text(TaskStrings.when),
      Wrap(spacing: 6, children: [
        for (final k in TaskMomentKind.values)
          ChoiceChip(label: Text(_kindLabel(k)), selected: d.kind == k, onSelected: (_) => _kind(k)),
      ]),
      if (d.kind == TaskMomentKind.prayer) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [
          for (final p in _kTaskPrayers)
            ChoiceChip(label: Text(p.labelAr), selected: d.prayer == p, onSelected: (_) => widget.onChanged(d.copyWith(prayer: p))),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: _offset,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          decoration: const InputDecoration(
            labelText: TaskStrings.prayerOffset,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
          ),
          onChanged: (v) {
            final n = int.tryParse(v.trim());
            if (n != null) widget.onChanged(d.copyWith(offsetMin: n < -720 ? -720 : (n > 720 ? 720 : n)));
          },
        ),
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(prayerReminderLabel(d.prayer, d.offsetMin), style: Theme.of(context).textTheme.bodySmall),
        ),
        OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event), label: Text(dateText)),
      ],
      if (d.kind == TaskMomentKind.at) ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _pickAt, icon: const Icon(Icons.schedule), label: Text(atText)),
      ],
      if (d.kind == TaskMomentKind.date) ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event), label: Text(dateText)),
      ],
      if (d.hasMoment) ...[
        const SizedBox(height: 12),
        const Text(TaskStrings.remindBefore),
        Wrap(spacing: 6, children: [
          for (final m in kBeforePresets)
            FilterChip(
              label: Text(TaskStrings.presetLabel(m)),
              selected: d.before.contains(m),
              onSelected: (_) => widget.onChanged(d.copyWith(before: toggleBefore(d.before, m))),
            ),
        ]),
        if (d.before.length >= kBeforeCount)
          Padding(padding: const EdgeInsets.only(top: 2), child: Text(TaskStrings.remindBeforeMax, style: Theme.of(context).textTheme.bodySmall)),
      ],
      const SizedBox(height: 12),
      TextField(
        controller: _group,
        maxLength: 60,
        decoration: const InputDecoration(
          labelText: TaskStrings.group,
          hintText: TaskStrings.groupHint,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
        ),
        onChanged: (v) => widget.onChanged(v.trim().isEmpty ? d.copyWith(clearGroup: true) : d.copyWith(group: v)),
      ),
    ]);
  }
}

void _snack(BuildContext context, String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

/// Edits the moment, the lead times and the group of one task.
Future<void> showTaskForm(BuildContext context, Idea task) async {
  final askAlarm = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _TaskFormSheet(task: task),
  );
  // asked after the sheet is closed, once, with the caller's context
  if (askAlarm == true && context.mounted) await offerExactAlarmOnce(context);
}

class _TaskFormSheet extends StatefulWidget {
  const _TaskFormSheet({required this.task});
  final Idea task;
  @override
  State<_TaskFormSheet> createState() => _TaskFormSheetState();
}

class _TaskFormSheetState extends State<_TaskFormSheet> {
  late TaskDraft _draft = TaskDraft.fromIdea(widget.task);

  Future<void> _save() async {
    if (!_draft.isComplete) {
      _snack(context, TaskStrings.momentIncomplete);
      return;
    }
    final saved = await repoOf<Idea>().upsert(widget.task.copyWithJson(_draft.toPatch()));
    await syncIdeaPrayerReminder(saved); // replaces the whole schedule of this task
    if (!mounted) return;
    Navigator.of(context).pop(_draft.hasMoment);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.task.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TaskMomentEditor(draft: _draft, onChanged: (d) => setState(() => _draft = d)),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: const Text(TaskStrings.save)),
        ]),
      ),
    );
  }
}

/// Adds many tasks at once: one line per task, one shared group and one shared moment.
/// [dateIso] pre-fills «date only», like the single-task field (today_v2.md §4).
Future<void> showBatchTasksForm(BuildContext context, {String? dateIso}) async {
  final out = await showModalBottomSheet<_BatchOutcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _BatchSheet(dateIso: dateIso),
  );
  if (out == null || !context.mounted) return;
  _snack(context, TaskStrings.created(out.count));
  if (out.askAlarm) await offerExactAlarmOnce(context);
}

class _BatchOutcome {
  const _BatchOutcome(this.count, this.askAlarm);
  final int count;
  final bool askAlarm;
}

class _BatchSheet extends StatefulWidget {
  const _BatchSheet({this.dateIso});
  final String? dateIso;
  @override
  State<_BatchSheet> createState() => _BatchSheetState();
}

class _BatchSheetState extends State<_BatchSheet> {
  final _lines = TextEditingController();
  late TaskDraft _draft = widget.dateIso == null ? const TaskDraft() : TaskDraft(kind: TaskMomentKind.date, dateIso: widget.dateIso);

  @override
  void dispose() {
    _lines.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_draft.isComplete) {
      _snack(context, TaskStrings.momentIncomplete);
      return;
    }
    final tasks = newTasksBatch(_lines.text, _draft);
    if (tasks.isEmpty) return;
    for (final t in tasks) {
      final saved = await repoOf<Idea>().upsert(t);
      await syncIdeaPrayerReminder(saved);
    }
    if (!mounted) return;
    Navigator.of(context).pop(_BatchOutcome(tasks.length, _draft.hasMoment));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(TaskStrings.addMany, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _lines,
            minLines: 4,
            maxLines: 10,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
              hintText: TaskStrings.manyHint,
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
            ),
          ),
          const SizedBox(height: 12),
          TaskMomentEditor(draft: _draft, onChanged: (d) => setState(() => _draft = d)),
          const SizedBox(height: 12),
          FilledButton(onPressed: _create, child: const Text(TaskStrings.manyCreate)),
        ]),
      ),
    );
  }
}

/// Short label of the moment of a task for its tile («الفجر + 15» or the time), null when it has none.
String? taskMomentLabel(Idea t) {
  if (t.remindAt != null) {
    final l = t.remindAt!.toLocal();
    return '${_two(l.hour)}:${_two(l.minute)}';
  }
  if (t.remindPrayer != null && t.remindDate != null) return prayerReminderLabel(t.remindPrayer!, t.remindOffsetMin);
  return null;
}

/// Short text of the lead times of a task, null when none.
String? taskBeforeLabel(Idea t) {
  if (t.remindBeforeMin.isEmpty) return null;
  final sorted = [...t.remindBeforeMin]..sort();
  return sorted.map(TaskStrings.presetLabel).join('، ');
}
