// OWNER: Member 5 (round M). Add, edit and delete a routine list.
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'habits_data.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';
import 'routine_data.dart';

/// [today] becomes start_date of a new list; [sortOrder] puts it at the end.
/// Completes with true when the list was deleted.
Future<bool> openRoutineForm(BuildContext context, {StepList? list, required int sortOrder, required String today}) async {
  final deleted = await Navigator.of(context).push(MaterialPageRoute<bool>(
    fullscreenDialog: true,
    builder: (_) => _RoutineForm(list: list, sortOrder: sortOrder, today: today),
  ));
  return deleted ?? false;
}

/// One step being edited. The id is kept, so renaming or moving a step keeps its history.
class _Draft {
  _Draft(this.id, String title, String minutes)
      : title = TextEditingController(text: title),
        minutes = TextEditingController(text: minutes);
  final String id;
  final TextEditingController title;
  final TextEditingController minutes;

  void dispose() {
    title.dispose();
    minutes.dispose();
  }
}

class _RoutineForm extends StatefulWidget {
  const _RoutineForm({this.list, required this.sortOrder, required this.today});
  final StepList? list;
  final int sortOrder;
  final String today;

  @override
  State<_RoutineForm> createState() => _RoutineFormState();
}

class _RoutineFormState extends State<_RoutineForm> {
  late final StepList? _old = widget.list;
  late final TextEditingController _title = TextEditingController(text: _old?.title ?? '');
  late String _start = _old?.startTime ?? '06:30';
  late int _daysMask = _old?.daysMask ?? 127;
  late final List<_Draft> _steps = _old == null
      ? [_newDraft()]
      : [for (final s in stepItems(_old)) _Draft(s.id, s.title, '${s.minutes}')];

  /// Disposed with the page: their fields may still be on screen when the step is removed.
  final List<_Draft> _removed = [];
  String? _titleError;
  String? _daysError;
  String? _stepsError;
  bool _saving = false;

  _Draft _newDraft() => _Draft(const Uuid().v4(), '', '10');

  @override
  void dispose() {
    _title.dispose();
    for (final d in [..._steps, ..._removed]) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTime() async {
    final parts = _start.split(':').map(int.parse).toList();
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: parts[0], minute: parts[1]));
    if (picked == null || !mounted) return;
    setState(() {
      _start = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    });
  }

  void _move(int from, int to) => setState(() => _steps.insert(to, _steps.removeAt(from)));

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    final items = <Map<String, dynamic>>[];
    var valid = _steps.isNotEmpty;
    for (final d in _steps) {
      final name = d.title.text.trim();
      final minutes = parseWholeNumber(d.minutes.text);
      if (name.isEmpty || minutes == null || minutes < 1 || minutes > 240) valid = false;
      items.add({'id': d.id, 'title': name, 'minutes': minutes});
    }
    setState(() {
      _titleError = title.isEmpty ? HabitsStrings.routineNameRequired : null;
      _daysError = _daysMask == 0 ? HabitsStrings.pickDay : null;
      _stepsError = valid ? null : HabitsStrings.stepsInvalid;
    });
    if (_titleError != null || _daysError != null || _stepsError != null) return;
    _saving = true;

    final base = _old ??
        StepList.create(title: title, startTime: _start, startDate: widget.today, sortOrder: widget.sortOrder);
    await repoOf<StepList>().upsert(base.copyWithJson({
      'title': title,
      'start_time': _start,
      'days_mask': _daysMask,
      'steps': {'items': items},
    }));
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(HabitsStrings.deleteRoutineQuestion),
        content: const Text(HabitsStrings.deleteRoutineBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text(HabitsStrings.cancel)),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: const Text(HabitsStrings.deleteConfirm)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await repoOf<StepList>().softDelete(_old!.id);
    if (mounted) Navigator.of(context).pop(true);
  }

  Widget _stepCard(int i) {
    final draft = _steps[i];
    return Card(
      key: ValueKey(draft.id),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Row(children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: draft.title,
                decoration: const InputDecoration(labelText: HabitsStrings.stepName),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: draft.minutes,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: HabitsStrings.stepMinutes),
              ),
            ),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            IconButton(
              tooltip: HabitsStrings.moveUp,
              onPressed: i == 0 ? null : () => _move(i, i - 1),
              icon: const Icon(Icons.arrow_upward),
            ),
            IconButton(
              tooltip: HabitsStrings.moveDown,
              onPressed: i == _steps.length - 1 ? null : () => _move(i, i + 1),
              icon: const Icon(Icons.arrow_downward),
            ),
            IconButton(
              tooltip: HabitsStrings.removeStep,
              onPressed: () => setState(() => _removed.add(_steps.removeAt(i))),
              icon: const Icon(Icons.close),
            ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.error);
    return Scaffold(
      body: SafeArea(
        // Not a lazy list: every field stays built while scrolling.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            HabitsHeader(title: _old == null ? HabitsStrings.newRoutine : HabitsStrings.editRoutine),
            const SizedBox(height: 10),
            TextField(
              controller: _title,
              decoration: InputDecoration(labelText: HabitsStrings.routineName, errorText: _titleError),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
              onPressed: _pickTime,
              child: Text('${HabitsStrings.startsAt} ${shortTime(_start)}'),
            ),
            const SizedBox(height: 10),
            const Text(HabitsStrings.days, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            Wrap(spacing: 6, children: [
              for (var i = 0; i < 7; i++)
                FilterChip(
                  label: Text(HabitsStrings.dayNames[i]),
                  selected: _daysMask & (1 << i) != 0,
                  onSelected: (_) => setState(() => _daysMask ^= 1 << i),
                ),
            ]),
            if (_daysError != null) Text(_daysError!, style: error),
            const SizedBox(height: 10),
            const Text(HabitsStrings.steps, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (var i = 0; i < _steps.length; i++) _stepCard(i),
            if (_stepsError != null) Text(_stepsError!, style: error),
            TextButton(
              onPressed: () => setState(() => _steps.add(_newDraft())),
              child: const Text(HabitsStrings.addStep),
            ),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _save,
              child: const Text(HabitsStrings.saveRoutine),
            ),
            if (_old != null)
              TextButton(onPressed: _delete, child: const Text(HabitsStrings.deleteRoutine)),
          ]),
        ),
      ),
    );
  }
}
