// OWNER: Member 4. Add/edit a routine (full-screen form).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/picker_field.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../settings/settings_logic.dart';
import 'schedule_providers.dart';
import 'schedule_strings.dart';

Future<void> showRoutineForm(BuildContext context, {Routine? initial}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => RoutineForm(initial: initial)));

String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
TimeOfDay? _parse(String? s) {
  if (s == null) return null;
  final p = s.split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  return h == null || m == null ? null : TimeOfDay(hour: h, minute: m);
}

class RoutineForm extends ConsumerStatefulWidget {
  const RoutineForm({super.key, this.initial});
  final Routine? initial;
  @override
  ConsumerState<RoutineForm> createState() => _RoutineFormState();
}

class _RoutineFormState extends ConsumerState<RoutineForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _startOffset;
  late final TextEditingController _endOffset;
  late final TextEditingController _duration;
  late final TextEditingController _order;
  late BlockKind _kind;
  late Set<int> _days;
  late StartMode _startMode;
  late EndMode _endMode;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  PrayerName? _startPrayer;
  PrayerName? _endPrayer;
  String? _companion;
  late bool _active;
  String? _error;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final r = widget.initial;
    _title = TextEditingController(text: r?.title ?? '');
    _startOffset = TextEditingController(text: '${r?.startOffsetMin ?? 0}');
    _endOffset = TextEditingController(text: '${r?.endOffsetMin ?? 0}');
    _duration = TextEditingController(text: r?.durationMin?.toString() ?? '');
    _order = TextEditingController(text: '${r?.sortOrder ?? 0}');
    _kind = r?.kind ?? BlockKind.other;
    _days = {r?.dayOfWeek ?? DateTime.now().weekday};
    _startMode = r?.startMode ?? StartMode.fixed;
    _endMode = r?.endMode ?? EndMode.fixed;
    _startTime = _parse(r?.startTime);
    _endTime = _parse(r?.endTime);
    _startPrayer = r?.startPrayer;
    _endPrayer = r?.endPrayer;
    _companion = r?.companionGoalId;
    _active = r?.active ?? true;
  }

  @override
  void dispose() {
    for (final c in [_title, _startOffset, _endOffset, _duration, _order]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTime(bool start) async {
    final t = await showTimePicker(context: context, initialTime: (start ? _startTime : _endTime) ?? const TimeOfDay(hour: 8, minute: 0));
    if (t != null) setState(() => start ? _startTime = t : _endTime = t);
  }

  Map<String, dynamic> _fields() => {
        'title': _title.text.trim(),
        'kind': _kind.wire,
        'sort_order': parseIntBounded(_order.text, min: 0, max: 999) ?? 0,
        'start_mode': _startMode.wire,
        'start_time': _startMode == StartMode.fixed ? _fmt(_startTime!) : null,
        'start_prayer': _startMode == StartMode.prayerRelative ? _startPrayer!.wire : null,
        'start_offset_min': _startMode == StartMode.prayerRelative ? (parseIntBounded(_startOffset.text, min: -600, max: 600) ?? 0) : 0,
        'end_mode': _endMode.wire,
        'end_time': _endMode == EndMode.fixed ? _fmt(_endTime!) : null,
        'end_prayer': _endMode == EndMode.prayerRelative ? _endPrayer!.wire : null,
        'end_offset_min': _endMode == EndMode.prayerRelative ? (parseIntBounded(_endOffset.text, min: -600, max: 600) ?? 0) : 0,
        'duration_min': _endMode == EndMode.duration ? parseIntBounded(_duration.text, min: 1, max: 1440) : null,
        'companion_goal_id': _kind == BlockKind.commute ? _companion : null,
        'active': _active,
      };

  String? _validateModes() {
    if (_startMode == StartMode.fixed && _startTime == null) return '${ScheduleStrings.startMode}: ${ScheduleStrings.pickTime}';
    if (_startMode == StartMode.prayerRelative && _startPrayer == null) return '${ScheduleStrings.startMode}: ${ScheduleStrings.prayer}';
    if (_endMode == EndMode.fixed && _endTime == null) return '${ScheduleStrings.endMode}: ${ScheduleStrings.pickTime}';
    if (_endMode == EndMode.prayerRelative && _endPrayer == null) return '${ScheduleStrings.endMode}: ${ScheduleStrings.prayer}';
    if (_endMode == EndMode.duration && parseIntBounded(_duration.text, min: 1, max: 1440) == null) return ScheduleStrings.durationMin;
    if (_days.isEmpty) return ScheduleStrings.pickDay;
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final err = _validateModes();
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final repo = repoOf<Routine>();
    final f = _fields();
    if (_editing) {
      await repo.upsert(widget.initial!.copyWithJson({...f, 'day_of_week': _days.first}));
    } else {
      for (final d in (_days.toList()..sort())) {
        final r = Routine.create(title: f['title'] as String, dayOfWeek: d);
        await repo.upsert(r.copyWithJson(f));
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(ScheduleStrings.confirmDelete),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text(ScheduleStrings.cancel)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text(ScheduleStrings.delete)),
        ],
      ),
    );
    if (ok == true) {
      await repoOf<Routine>().softDelete(widget.initial!.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  Widget _timeButton(TimeOfDay? t, bool start) => OutlinedButton.icon(
        onPressed: () => _pickTime(start),
        icon: const Icon(Icons.schedule),
        label: Text(t == null ? ScheduleStrings.pickTime : _fmt(t)),
      );

  Widget _offsetField(TextEditingController c) => TextFormField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(signed: true),
        decoration: const InputDecoration(labelText: ScheduleStrings.offsetMin, border: OutlineInputBorder()),
        validator: (v) => parseIntBounded(v, min: -600, max: 600) == null ? ScheduleStrings.invalid : null,
      );

  @override
  Widget build(BuildContext context) {
    final goals = (ref.watch(scheduleGoalsProvider).valueOrNull ?? const <Goal>[]).where((g) => g.deletedAt == null).toList();
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? ScheduleStrings.editRoutine : ScheduleStrings.addRoutine),
        actions: [
          if (_editing) IconButton(tooltip: ScheduleStrings.delete, icon: const Icon(Icons.delete_outline), onPressed: _delete),
          TextButton(onPressed: _save, child: const Text(ScheduleStrings.save)),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: ScheduleStrings.title, border: OutlineInputBorder()),
            validator: (v) => (v ?? '').trim().isEmpty ? ScheduleStrings.required : null,
          ),
          gap,
          PickerField<BlockKind>(label: ScheduleStrings.kind, value: _kind, options: BlockKind.values, labelOf: (k) => k.labelAr, onChanged: (k) => setState(() => _kind = k)),
          gap,
          Text(_editing ? ScheduleStrings.day : ScheduleStrings.days, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (var d = 1; d <= 7; d++)
              FilterChip(
                label: Text(ScheduleStrings.weekDays[d - 1]),
                selected: _days.contains(d),
                onSelected: (sel) => setState(() {
                  if (_editing) {
                    _days = {d};
                  } else {
                    sel ? _days.add(d) : _days.remove(d);
                  }
                }),
              ),
          ]),
          gap,
          Text(ScheduleStrings.startMode, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          SegmentedButton<StartMode>(
            segments: const [
              ButtonSegment(value: StartMode.fixed, label: Text(ScheduleStrings.fixedTime)),
              ButtonSegment(value: StartMode.prayerRelative, label: Text(ScheduleStrings.prayerRelative)),
              ButtonSegment(value: StartMode.afterPrevious, label: Text(ScheduleStrings.afterPrevious)),
            ],
            selected: {_startMode},
            onSelectionChanged: (s) => setState(() => _startMode = s.first),
          ),
          const SizedBox(height: 10),
          if (_startMode == StartMode.fixed) Align(alignment: AlignmentDirectional.centerStart, child: _timeButton(_startTime, true)),
          if (_startMode == StartMode.prayerRelative) ...[
            PickerField<PrayerName>(label: ScheduleStrings.prayer, value: _startPrayer, options: PrayerName.values, labelOf: (p) => p.labelAr, onChanged: (p) => setState(() => _startPrayer = p)),
            const SizedBox(height: 10),
            _offsetField(_startOffset),
          ],
          if (_startMode == StartMode.afterPrevious) Text(ScheduleStrings.afterPreviousHint, style: Theme.of(context).textTheme.bodySmall),
          gap,
          Text(ScheduleStrings.endMode, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          SegmentedButton<EndMode>(
            segments: const [
              ButtonSegment(value: EndMode.fixed, label: Text(ScheduleStrings.fixedTime)),
              ButtonSegment(value: EndMode.prayerRelative, label: Text(ScheduleStrings.prayerRelative)),
              ButtonSegment(value: EndMode.duration, label: Text(ScheduleStrings.duration)),
            ],
            selected: {_endMode},
            onSelectionChanged: (s) => setState(() => _endMode = s.first),
          ),
          const SizedBox(height: 10),
          if (_endMode == EndMode.fixed) Align(alignment: AlignmentDirectional.centerStart, child: _timeButton(_endTime, false)),
          if (_endMode == EndMode.prayerRelative) ...[
            PickerField<PrayerName>(label: ScheduleStrings.prayer, value: _endPrayer, options: PrayerName.values, labelOf: (p) => p.labelAr, onChanged: (p) => setState(() => _endPrayer = p)),
            const SizedBox(height: 10),
            _offsetField(_endOffset),
          ],
          if (_endMode == EndMode.duration)
            TextFormField(
              controller: _duration,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: ScheduleStrings.durationMin, border: OutlineInputBorder()),
            ),
          gap,
          TextFormField(
            controller: _order,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: ScheduleStrings.order, border: OutlineInputBorder()),
            validator: (v) => parseIntBounded(v, min: 0, max: 999) == null ? ScheduleStrings.invalid : null,
          ),
          if (_kind == BlockKind.commute) ...[
            gap,
            PickerField<String?>(
              label: ScheduleStrings.companionGoal,
              value: _companion,
              options: [null, ...goals.map((g) => g.id)],
              labelOf: (id) => id == null ? ScheduleStrings.none : goals.firstWhere((g) => g.id == id).title,
              onChanged: (id) => setState(() => _companion = id),
            ),
          ],
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text(ScheduleStrings.active), value: _active, onChanged: (v) => setState(() => _active = v)),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 80),
        ]),
      ),
    );
  }
}
