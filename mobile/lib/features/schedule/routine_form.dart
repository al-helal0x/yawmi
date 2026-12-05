// OWNER: Member 4. Add/edit ONE routine (phase 3 §2): the days it runs on are a mask on the SAME entity.
//  * "كل الأيام" edits the base fields; "هذا اليوم فقط" writes `day_overrides[weekday]` (only what differs);
//  * unticking a day removes its bit and its override; nothing is copied per day, so every screen follows.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/picker_field.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../settings/settings_logic.dart';
import 'routine_logic.dart';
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
  late final TextEditingController _margin;
  late BlockKind _kind;
  late Set<int> _days;
  late StartMode _startMode;
  late EndMode _endMode;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  PrayerName? _startPrayer;
  PrayerName? _endPrayer;
  String? _companion;
  String? _fromPlace;
  String? _toPlace;
  late bool _active;
  late bool _learn;
  String? _error;

  /// null = editing the base ("all days"); a weekday = editing that day's override.
  int? _scope;
  final Map<int?, Map<String, dynamic>> _drafts = {}; // visited scopes -> field values
  late Set<int> _offDays; // weekdays switched off (override active:false)

  bool get _editing => widget.initial != null;
  Routine? get _r => widget.initial;

  @override
  void initState() {
    super.initState();
    final r = _r;
    _kind = r?.kind ?? BlockKind.other;
    _days = r != null ? daysOfRoutine(r) : {DateTime.now().weekday};
    _order = TextEditingController(text: '${r?.sortOrder ?? 0}');
    _margin = TextEditingController(text: r?.marginMin?.toString() ?? '');
    _companion = r?.companionGoalId;
    _fromPlace = r?.fromPlaceId;
    _toPlace = r?.toPlaceId;
    _active = r?.active ?? true;
    _learn = r?.learn ?? true;
    _offDays = {
      if (r != null)
        for (final e in r.dayOverrides.entries)
          if (e.value is Map && (e.value as Map)['active'] == false) int.parse(e.key),
    };
    _title = TextEditingController();
    _startOffset = TextEditingController();
    _endOffset = TextEditingController();
    _duration = TextEditingController();
    _loadFields(r != null ? baseFieldsOf(r) : {'title': '', 'start_mode': 'fixed', 'start_time': null, 'start_prayer': null, 'start_offset_min': 0, 'end_mode': 'fixed', 'end_time': null, 'end_prayer': null, 'end_offset_min': 0, 'duration_min': null});
  }

  @override
  void dispose() {
    for (final c in [_title, _startOffset, _endOffset, _duration, _order, _margin]) {
      c.dispose();
    }
    super.dispose();
  }

  void _loadFields(Map<String, dynamic> f) {
    _title.text = (f['title'] as String?) ?? '';
    _startMode = StartMode.fromWire((f['start_mode'] as String?) ?? 'fixed');
    _endMode = EndMode.fromWire((f['end_mode'] as String?) ?? 'fixed');
    _startTime = _parse(f['start_time'] as String?);
    _endTime = _parse(f['end_time'] as String?);
    _startPrayer = f['start_prayer'] == null ? null : PrayerName.fromWire(f['start_prayer'] as String);
    _endPrayer = f['end_prayer'] == null ? null : PrayerName.fromWire(f['end_prayer'] as String);
    _startOffset.text = '${f['start_offset_min'] ?? 0}';
    _endOffset.text = '${f['end_offset_min'] ?? 0}';
    _duration.text = f['duration_min']?.toString() ?? '';
  }

  /// Current field values in the override-key vocabulary (only the ones relevant for the chosen modes).
  Map<String, dynamic> _collect() => {
        'title': _title.text.trim(),
        'start_mode': _startMode.wire,
        'start_time': _startMode == StartMode.fixed && _startTime != null ? _fmt(_startTime!) : null,
        'start_prayer': _startMode == StartMode.prayerRelative ? _startPrayer?.wire : null,
        'start_offset_min': _startMode == StartMode.prayerRelative ? (parseIntBounded(_startOffset.text, min: -600, max: 600) ?? 0) : 0,
        'end_mode': _endMode.wire,
        'end_time': _endMode == EndMode.fixed && _endTime != null ? _fmt(_endTime!) : null,
        'end_prayer': _endMode == EndMode.prayerRelative ? _endPrayer?.wire : null,
        'end_offset_min': _endMode == EndMode.prayerRelative ? (parseIntBounded(_endOffset.text, min: -600, max: 600) ?? 0) : 0,
        'duration_min': _endMode == EndMode.duration ? parseIntBounded(_duration.text, min: 1, max: 1440) : null,
      };

  void _switchScope(int? to) {
    _drafts[_scope] = _collect(); // keep what was typed in the scope we leave
    final r = _r;
    final saved = _drafts[to] ?? (to == null ? (r != null ? baseFieldsOf(r) : _drafts[null]!) : (r != null ? effectiveFieldsOf(r, to) : _drafts[null]!));
    setState(() {
      _scope = to;
      _loadFields(saved);
    });
  }

  Future<void> _pickTime(bool start) async {
    final t = await showTimePicker(context: context, initialTime: (start ? _startTime : _endTime) ?? const TimeOfDay(hour: 8, minute: 0));
    if (t != null) setState(() => start ? _startTime = t : _endTime = t);
  }

  String? _validateFields(Map<String, dynamic> f) {
    if ((f['title'] as String).isEmpty) return ScheduleStrings.required;
    if (f['start_mode'] == 'fixed' && f['start_time'] == null) return '${ScheduleStrings.startMode}: ${ScheduleStrings.pickTime}';
    if (f['start_mode'] == 'prayer_relative' && f['start_prayer'] == null) return '${ScheduleStrings.startMode}: ${ScheduleStrings.prayer}';
    if (f['end_mode'] == 'fixed' && f['end_time'] == null) return '${ScheduleStrings.endMode}: ${ScheduleStrings.pickTime}';
    if (f['end_mode'] == 'prayer_relative' && f['end_prayer'] == null) return '${ScheduleStrings.endMode}: ${ScheduleStrings.prayer}';
    if (f['end_mode'] == 'duration' && f['duration_min'] == null) return ScheduleStrings.durationMin;
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_days.isEmpty) {
      setState(() => _error = ScheduleStrings.pickDay);
      return;
    }
    _drafts[_scope] = _collect();
    // the base must always be complete and valid
    final base = _drafts[null] ?? (_r != null ? baseFieldsOf(_r!) : _collect());
    final baseErr = _validateFields(base);
    if (baseErr != null) {
      setState(() => _error = baseErr);
      return;
    }
    final edited = <int, Map<String, dynamic>>{
      for (final e in _drafts.entries)
        if (e.key != null && _days.contains(e.key)) e.key!: e.value,
    };
    for (final e in edited.entries) {
      final err = _validateFields(e.value);
      if (err != null) {
        setState(() => _error = '${ScheduleStrings.weekDays[e.key - 1]}: $err');
        return;
      }
    }
    final overrides = buildOverrides(existing: _r?.dayOverrides ?? const {}, days: _days, base: base, editedByDay: edited, offDays: _offDays.intersection(_days));
    final patch = <String, dynamic>{
      ...base,
      'kind': _kind.wire,
      'sort_order': parseIntBounded(_order.text, min: 0, max: 999) ?? 0,
      'days_mask': maskOfDays(_days),
      'day_of_week': lowestDay(_days), // NOT NULL for old readers
      'day_overrides': overrides,
      'companion_goal_id': _kind == BlockKind.commute ? _companion : null,
      'from_place_id': _kind == BlockKind.commute ? _fromPlace : null,
      'to_place_id': _kind == BlockKind.commute ? _toPlace : null,
      'margin_min': _kind == BlockKind.commute ? parseIntBounded(_margin.text, min: 0, max: 240) : null,
      'learn': _learn,
      'active': _active,
    };
    final repo = repoOf<Routine>();
    final existing = _r;
    if (existing != null) {
      await repo.upsert(existing.copyWithJson(patch));
    } else {
      await repo.upsert(Routine.create(title: base['title'] as String, dayOfWeek: lowestDay(_days)).copyWithJson(patch));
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
    final places = (ref.watch(schedulePlacesProvider).valueOrNull ?? const <Place>[]).where((p) => p.deletedAt == null).toList();
    final theme = Theme.of(context);
    const gap = SizedBox(height: 14);
    final daysSorted = _days.toList()..sort();
    final dayScope = _scope != null && _days.contains(_scope);
    String placeName(String? id) => id == null ? ScheduleStrings.none : places.where((p) => p.id == id).map((p) => p.name).firstOrNull ?? ScheduleStrings.none;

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
          PickerField<BlockKind>(label: ScheduleStrings.kind, value: _kind, options: BlockKind.values, labelOf: (k) => k.labelAr, onChanged: (k) => setState(() => _kind = k)),
          gap,
          Text(ScheduleStrings.days, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (var d = 1; d <= 7; d++)
              FilterChip(
                label: Text(ScheduleStrings.weekDays[d - 1]),
                selected: _days.contains(d),
                onSelected: (sel) => setState(() {
                  if (sel) {
                    _days.add(d);
                  } else {
                    _days.remove(d); // its bit and its override go away on save
                    _drafts.remove(d);
                    _offDays.remove(d);
                    if (_scope == d) _switchScope(null);
                  }
                }),
              ),
          ]),
          gap,
          // ---- scope: base (all days) vs one weekday ----
          if (_days.length > 1) ...[
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text(ScheduleStrings.scopeAll)),
                ButtonSegment(value: true, label: Text(ScheduleStrings.scopeDay)),
              ],
              selected: {dayScope},
              onSelectionChanged: (s) => _switchScope(s.first ? daysSorted.first : null),
            ),
            const SizedBox(height: 6),
            Text(ScheduleStrings.scopeHint, style: theme.textTheme.bodySmall),
            if (dayScope) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                for (final d in daysSorted)
                  ChoiceChip(label: Text(ScheduleStrings.weekDays[d - 1]), selected: _scope == d, onSelected: (_) => _switchScope(d)),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(ScheduleStrings.dayOff),
                value: _offDays.contains(_scope),
                onChanged: (v) => setState(() => v ? _offDays.add(_scope!) : _offDays.remove(_scope)),
              ),
            ],
            gap,
          ],
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: ScheduleStrings.title, border: OutlineInputBorder()),
            validator: (v) => (v ?? '').trim().isEmpty ? ScheduleStrings.required : null,
          ),
          gap,
          Text(ScheduleStrings.startMode, style: theme.textTheme.labelLarge),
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
          if (_startMode == StartMode.afterPrevious) Text(ScheduleStrings.afterPreviousHint, style: theme.textTheme.bodySmall),
          gap,
          Text(ScheduleStrings.endMode, style: theme.textTheme.labelLarge),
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
            Text(ScheduleStrings.route, style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            PickerField<String?>(label: ScheduleStrings.fromPlace, value: _fromPlace, options: [null, ...places.map((p) => p.id)], labelOf: placeName, onChanged: (id) => setState(() => _fromPlace = id)),
            const SizedBox(height: 10),
            PickerField<String?>(label: ScheduleStrings.toPlace, value: _toPlace, options: [null, ...places.map((p) => p.id)], labelOf: placeName, onChanged: (id) => setState(() => _toPlace = id)),
            const SizedBox(height: 10),
            TextFormField(
              controller: _margin,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: ScheduleStrings.marginOverride, border: OutlineInputBorder()),
              validator: (v) => (v ?? '').trim().isEmpty || parseIntBounded(v, min: 0, max: 240) != null ? null : ScheduleStrings.invalid,
            ),
            gap,
            PickerField<String?>(
              label: ScheduleStrings.companionGoal,
              value: _companion,
              options: [null, ...goals.map((g) => g.id)],
              labelOf: (id) => id == null ? ScheduleStrings.none : goals.firstWhere((g) => g.id == id).title,
              onChanged: (id) => setState(() => _companion = id),
            ),
          ],
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text(ScheduleStrings.learnToggle), subtitle: const Text(ScheduleStrings.learnHint), value: _learn, onChanged: (v) => setState(() => _learn = v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text(ScheduleStrings.active), value: _active, onChanged: (v) => setState(() => _active = v)),
          if (_error != null) Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: 80),
        ]),
      ),
    );
  }
}
