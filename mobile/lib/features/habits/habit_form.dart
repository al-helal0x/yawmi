// OWNER: Member 5 (round L). Add, edit and delete a habit (docs/design/habits/AddHabit).
import 'package:flutter/material.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'habits_data.dart';
import 'habits_strings.dart';
import 'habits_widgets.dart';

const List<String> kHabitColors = ['#0f5c5c', '#8a5a14', '#5b4b8a', '#2f6b3c', '#9a4a3a'];

/// [today] becomes start_date of a new habit; [sortOrder] puts it at the end of the list.
Future<void> openHabitForm(BuildContext context, {Habit? habit, required int sortOrder, required String today}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _HabitForm(habit: habit, sortOrder: sortOrder, today: today),
    ));

class _HabitForm extends StatefulWidget {
  const _HabitForm({this.habit, required this.sortOrder, required this.today});
  final Habit? habit;
  final int sortOrder;
  final String today;

  @override
  State<_HabitForm> createState() => _HabitFormState();
}

class _HabitFormState extends State<_HabitForm> {
  late final Habit? _old = widget.habit;
  late final TextEditingController _title = TextEditingController(text: _old?.title ?? '');
  late final TextEditingController _target =
      TextEditingController(text: _old == null || _old.measure == 'check' ? '' : '${_old.target}');
  late final TextEditingController _unit = TextEditingController(text: _old?.unit ?? '');
  late String _freq = _old?.freq ?? 'daily';
  late int _daysMask = _old?.daysMask ?? 0;
  late int _weeklyCount = (_old?.weeklyCount ?? 0) > 0 ? _old!.weeklyCount : 3;
  late String _timeMode = _old?.timeMode ?? 'any';
  late PrayerName _prayer = _old?.prayer ?? PrayerName.fajr;
  late String? _timeOfDay = _old?.timeOfDay;
  late String _measure = _old?.measure ?? 'check';
  late String _color = _old?.color ?? kHabitColors.first;
  String? _titleError;
  String? _daysError;
  String? _timeError;
  String? _targetError;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    _unit.dispose();
    super.dispose();
  }

  void _setMeasure(String measure) => setState(() {
        if (measure == _measure) return;
        _measure = measure;
        _target.text = measure == 'count' ? '8' : (measure == 'minutes' ? '30' : '');
        _unit.text = measure == 'count' ? HabitsStrings.cups : '';
        _targetError = null;
      });

  void _suggest(String title, String measure) {
    _title.text = title;
    _setMeasure(measure);
  }

  Future<void> _pickTime() async {
    final parts = (_timeOfDay ?? '08:00').split(':').map(int.parse).toList();
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: parts[0], minute: parts[1]));
    if (picked == null || !mounted) return;
    setState(() {
      _timeOfDay = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      _timeError = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    final target = _measure == 'check' ? 1 : parseWholeNumber(_target.text);
    setState(() {
      _titleError = title.isEmpty ? HabitsStrings.nameRequired : null;
      _daysError = _freq == 'days' && _daysMask == 0 ? HabitsStrings.pickDay : null;
      _timeError = _timeMode == 'time' && _timeOfDay == null ? HabitsStrings.pickTime : null;
      _targetError = target == null || target < 1 ? HabitsStrings.targetInvalid : null;
    });
    if (_titleError != null || _daysError != null || _timeError != null || _targetError != null) return;
    _saving = true;

    final unit = _unit.text.trim();
    final fields = <String, dynamic>{
      'title': title,
      'color': _color,
      'freq': _freq,
      'days_mask': _freq == 'days' ? _daysMask : 0,
      'weekly_count': _freq == 'weekly' ? _weeklyCount : 0,
      'time_mode': _timeMode,
      'prayer': _timeMode == 'prayer' ? _prayer.wire : null,
      'time_of_day': _timeMode == 'time' ? _timeOfDay : null,
      'measure': _measure,
      'target': target,
      'unit': _measure == 'count' && unit.isNotEmpty ? unit : null,
    };
    // A new row starts from the defaults; the fields above are then applied to both cases.
    final base = _old ?? Habit.create(title: title, startDate: widget.today, sortOrder: widget.sortOrder);
    await repoOf<Habit>().upsert(base.copyWithJson(fields));
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(HabitsStrings.deleteQuestion),
        content: const Text(HabitsStrings.deleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text(HabitsStrings.cancel)),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text(HabitsStrings.deleteConfirm)),
        ],
      ),
    );
    if (yes != true) return;
    await repoOf<Habit>().softDelete(_old!.id);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _choice(String label, bool selected, VoidCallback onTap) => ChoiceChip(
        label: Text(label),
        selected: selected,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onSelected: (_) => onTap(),
      );

  Widget _section(String title, List<Widget> children, {String? note, String? error}) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
              if (note != null) Text(note, style: const TextStyle(fontSize: 12)),
            ]),
            const SizedBox(height: 8),
            ...children,
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(error, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.error)),
              ),
          ]),
        ),
      );

  Widget _chips(List<Widget> chips) => Wrap(spacing: 6, runSpacing: 6, children: chips);

  @override
  Widget build(BuildContext context) {
    final editing = _old != null;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(editing ? HabitsStrings.editTitle : HabitsStrings.newTitle),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(HabitsStrings.close),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _title,
              decoration: InputDecoration(
                labelText: HabitsStrings.name,
                errorText: _titleError,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            if (!editing) ...[
              _chips([
                ActionChip(
                  label: const Text(HabitsStrings.suggestWater),
                  onPressed: () => _suggest(HabitsStrings.suggestWater, 'count'),
                ),
                ActionChip(
                  label: const Text(HabitsStrings.suggestWalk),
                  onPressed: () => _suggest(HabitsStrings.suggestWalk, 'minutes'),
                ),
                ActionChip(
                  label: const Text(HabitsStrings.suggestAdhkar),
                  onPressed: () => _suggest(HabitsStrings.suggestAdhkar, 'check'),
                ),
              ]),
              const SizedBox(height: 10),
            ],
            _section(HabitsStrings.howOften, error: _daysError, [
              _chips([
                _choice(HabitsStrings.daily, _freq == 'daily', () => setState(() => _freq = 'daily')),
                _choice(HabitsStrings.someDays, _freq == 'days', () => setState(() => _freq = 'days')),
                _choice(HabitsStrings.timesPerWeek, _freq == 'weekly', () => setState(() => _freq = 'weekly')),
              ]),
              if (_freq == 'days') ...[
                const SizedBox(height: 8),
                _chips([
                  for (var i = 0; i < 7; i++)
                    FilterChip(
                      label: Text(HabitsStrings.dayNames[i]),
                      selected: _daysMask & (1 << i) != 0,
                      onSelected: (_) => setState(() => _daysMask ^= 1 << i),
                    ),
                ]),
              ],
              if (_freq == 'weekly') ...[
                const SizedBox(height: 8),
                _chips([
                  for (var n = 1; n <= 7; n++)
                    _choice('$n', _weeklyCount == n, () => setState(() => _weeklyCount = n)),
                ]),
              ],
            ]),
            _section(HabitsStrings.when, note: HabitsStrings.optional, error: _timeError, [
              _chips([
                _choice(HabitsStrings.anyTime, _timeMode == 'any', () => setState(() => _timeMode = 'any')),
                _choice(HabitsStrings.afterPrayer, _timeMode == 'prayer', () => setState(() => _timeMode = 'prayer')),
                _choice(HabitsStrings.atTime, _timeMode == 'time', () => setState(() => _timeMode = 'time')),
              ]),
              if (_timeMode == 'prayer') ...[
                const SizedBox(height: 8),
                _chips([
                  for (final p in PrayerName.values)
                    if (p != PrayerName.sunrise) _choice(p.labelAr, _prayer == p, () => setState(() => _prayer = p)),
                ]),
              ],
              if (_timeMode == 'time') ...[
                const SizedBox(height: 8),
                OutlinedButton(onPressed: _pickTime, child: Text(_timeOfDay ?? HabitsStrings.pickTime)),
              ],
            ]),
            _section(HabitsStrings.howMeasured, error: _targetError, [
              _chips([
                _choice(HabitsStrings.check, _measure == 'check', () => _setMeasure('check')),
                _choice(HabitsStrings.count, _measure == 'count', () => _setMeasure('count')),
                _choice(HabitsStrings.minutes, _measure == 'minutes', () => _setMeasure('minutes')),
              ]),
              if (_measure != 'check')
                TextField(
                  controller: _target,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: HabitsStrings.target),
                ),
              if (_measure == 'count')
                TextField(controller: _unit, decoration: const InputDecoration(labelText: HabitsStrings.unit)),
            ]),
            _section(HabitsStrings.color, [
              Wrap(spacing: 8, children: [
                for (var i = 0; i < kHabitColors.length; i++)
                  Semantics(
                    button: true,
                    selected: _color == kHabitColors[i],
                    label: HabitsStrings.colorLabel(i + 1),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() => _color = kHabitColors[i]),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: habitColor(kHabitColors[i]),
                          shape: BoxShape.circle,
                          border: _color == kHabitColors[i]
                              ? Border.all(color: Theme.of(context).colorScheme.onSurface, width: 3)
                              : null,
                        ),
                      ),
                    ),
                  ),
              ]),
            ]),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
              onPressed: _save,
              child: Text(editing ? HabitsStrings.save : HabitsStrings.add),
            ),
            if (editing)
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                onPressed: _delete,
                child: const Text(HabitsStrings.delete),
              ),
          ]),
        ),
      ),
    );
  }
}
