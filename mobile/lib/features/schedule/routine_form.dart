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
import 'trip_legs_logic.dart';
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

/// Form state of one trip leg (rule T): `before` ends where the routine starts, `after` starts where it ends.
class _Leg {
  _Leg(this.side);
  final String side;
  bool enabled = false;
  String? other; // the place at the other end (from for `before`, to for `after`)
  final TextEditingController duration = TextEditingController();
  bool touched = false; // the user typed a duration: never overwrite it with a prefill
  bool prefilled = false;
  Routine? existing;
  Set<int> off = {}; // weekdays with no trip
  Map<int, int> durByDay = {}; // weekday -> different duration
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
  String? _place; // the routine's own place (trip legs start/end here)
  final _Leg _before = _Leg(kLegBefore);
  final _Leg _after = _Leg(kLegAfter);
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
    _place = r?.placeId;
    if (r != null) {
      final all = ref.read(routinesProvider).valueOrNull ?? const <Routine>[];
      for (final leg in [_before, _after]) {
        final e = legOf(all, r.id, leg.side);
        if (e == null) continue;
        leg.existing = e;
        leg.enabled = true;
        leg.other = leg.side == kLegBefore ? e.fromPlaceId : e.toPlaceId;
        leg.duration.text = '${e.durationMin ?? ''}';
        leg.touched = true; // a saved duration is the user's
        final ov = readLegOverrides(e.dayOverrides);
        leg.off = ov.off;
        leg.durByDay = ov.duration;
      }
    }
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
    for (final c in [_title, _startOffset, _endOffset, _duration, _order, _margin, _before.duration, _after.duration]) {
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
    patch['place_id'] = _place;
    final legErr = _validateLegs();
    if (legErr != null) {
      setState(() => _error = legErr);
      return;
    }
    final repo = repoOf<Routine>();
    final existing = _r;
    final Routine saved;
    if (existing != null) {
      saved = await repo.upsert(existing.copyWithJson(patch));
    } else {
      saved = await repo.upsert(Routine.create(title: base['title'] as String, dayOfWeek: lowestDay(_days)).copyWithJson(patch));
    }
    await _saveLegs(saved);
    if (mounted) Navigator.of(context).pop();
  }

  // ------------------------------------------------------------------ trip legs (rule T)

  bool get _legsAllowed => _kind != BlockKind.commute;

  String _placeName(List<Place> places, String? id) => places.where((p) => p.id == id).map((p) => p.name).firstOrNull ?? '؟';

  String? _legFrom(_Leg l) => l.side == kLegBefore ? l.other : _place;
  String? _legTo(_Leg l) => l.side == kLegBefore ? _place : l.other;

  /// Rule P: fill the duration from the matching commute routine / the last 8 trips of this pair (never over a typed value).
  void _prefill(_Leg l) {
    if (l.touched && l.duration.text.trim().isNotEmpty) return;
    final routines = ref.read(routinesProvider).valueOrNull ?? const <Routine>[];
    final trips = ref.read(scheduleTripsProvider).valueOrNull ?? const <Trip>[];
    final v = prefillForPair(routines: routines.where((r) => r.anchorRoutineId == null), trips: trips, fromId: _legFrom(l), toId: _legTo(l));
    if (v != null) {
      l.duration.text = '$v';
      l.prefilled = true;
    }
  }

  String? _validateLegs() {
    if (!_legsAllowed) return null;
    for (final l in [_before, _after]) {
      if (!l.enabled) continue;
      if (_place == null || l.other == null) return ScheduleStrings.tripNeeds;
      if (parseIntBounded(l.duration.text, min: 1, max: 1440) == null) return ScheduleStrings.tripBadDuration;
    }
    return null;
  }

  /// Saves (or removes) the two legs together with the routine; each leg is a normal commute routine glued to it.
  Future<void> _saveLegs(Routine main) async {
    final repo = repoOf<Routine>();
    final places = ref.read(schedulePlacesProvider).valueOrNull ?? const <Place>[];
    for (final l in [_before, _after]) {
      final keep = _legsAllowed && l.enabled;
      if (!keep) {
        if (l.existing != null) await repo.softDelete(l.existing!.id);
        continue;
      }
      final from = _legFrom(l)!;
      final to = _legTo(l)!;
      final patch = <String, dynamic>{
        'title': legTitle(_placeName(places, from), _placeName(places, to)),
        'kind': BlockKind.commute.wire,
        'day_of_week': lowestDay(_days),
        'days_mask': null, // a leg runs exactly on its anchor's days
        'day_overrides': pruneOverrides(legOverrides(offDays: l.off, durationByDay: l.durByDay), _days),
        'start_mode': StartMode.afterPrevious.wire,
        'start_time': '00:00', // ignored by the engine
        'start_prayer': null,
        'start_offset_min': 0,
        'end_mode': EndMode.duration.wire,
        'end_time': null,
        'end_prayer': null,
        'end_offset_min': 0,
        'duration_min': parseIntBounded(l.duration.text, min: 1, max: 1440),
        'from_place_id': from,
        'to_place_id': to,
        'anchor_routine_id': main.id,
        'anchor_side': l.side,
        'learn': false,
        'active': main.active,
        'sort_order': main.sortOrder + 1,
      };
      final e = l.existing;
      if (e != null) {
        await repo.upsert(e.copyWithJson(patch));
      } else {
        await repo.upsert(Routine.create(title: patch['title'] as String, dayOfWeek: lowestDay(_days)).copyWithJson(patch));
      }
    }
  }

  Widget _legCard(_Leg l, List<Place> places, bool dayScope) {
    final theme = Theme.of(context);
    final before = l.side == kLegBefore;
    final dayOff = dayScope && l.off.contains(_scope);
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(before ? ScheduleStrings.tripBefore : ScheduleStrings.tripAfter),
            value: l.enabled,
            onChanged: (v) => setState(() {
              l.enabled = v;
              if (v) _prefill(l);
            }),
          ),
          if (l.enabled) ...[
            if (before)
              PickerField<String?>(
                label: ScheduleStrings.tripFrom,
                value: l.other,
                options: [null, ...places.map((p) => p.id)],
                labelOf: (id) => id == null ? ScheduleStrings.none : _placeName(places, id),
                onChanged: (id) => setState(() {
                  l.other = id;
                  _prefill(l);
                }),
              )
            else
              Text('${ScheduleStrings.tripFrom}: ${_place == null ? ScheduleStrings.routinePlace : _placeName(places, _place)}', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 10),
            if (before)
              Text('${ScheduleStrings.tripTo}: ${_place == null ? ScheduleStrings.routinePlace : _placeName(places, _place)}', style: theme.textTheme.bodyMedium)
            else
              PickerField<String?>(
                label: ScheduleStrings.tripTo,
                value: l.other,
                options: [null, ...places.map((p) => p.id)],
                labelOf: (id) => id == null ? ScheduleStrings.none : _placeName(places, id),
                onChanged: (id) => setState(() {
                  l.other = id;
                  _prefill(l);
                }),
              ),
            const SizedBox(height: 10),
            TextFormField(
              controller: l.duration,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: ScheduleStrings.tripMin,
                helperText: l.prefilled && !l.touched ? ScheduleStrings.tripPrefilled : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {
                l.touched = true;
                l.prefilled = false;
              }),
            ),
            if (dayScope) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(before ? ScheduleStrings.noTripBeforeToday : ScheduleStrings.noTripAfterToday),
                value: dayOff,
                onChanged: (v) => setState(() => v ? l.off.add(_scope!) : l.off.remove(_scope)),
              ),
              if (!dayOff)
                TextFormField(
                  key: ValueKey('${l.side}-$_scope'),
                  initialValue: l.durByDay[_scope]?.toString() ?? '',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: ScheduleStrings.tripDiffToday, border: OutlineInputBorder()),
                  onChanged: (v) {
                    final n = parseIntBounded(v, min: 1, max: 1440);
                    if (n == null) {
                      l.durByDay.remove(_scope);
                    } else {
                      l.durByDay[_scope!] = n;
                    }
                  },
                ),
            ],
          ],
        ]),
      ),
    );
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
      // deleting the routine deletes its trip legs too (they make no sense alone)
      final all = ref.read(routinesProvider).valueOrNull ?? const <Routine>[];
      for (final leg in legsOf(all, widget.initial!.id)) {
        await repoOf<Routine>().softDelete(leg.id);
      }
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
          gap,
          PickerField<String?>(
            label: ScheduleStrings.routinePlace,
            value: _place,
            options: [null, ...places.map((p) => p.id)],
            labelOf: placeName,
            onChanged: (id) => setState(() {
              _place = id;
              for (final l in [_before, _after]) {
                if (l.enabled) _prefill(l);
              }
            }),
            icon: Icons.place_outlined,
          ),
          if (_legsAllowed) ...[
            gap,
            Text(ScheduleStrings.tripsSection, style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(ScheduleStrings.tripsHint, style: theme.textTheme.bodySmall),
            _legCard(_before, places, dayScope),
            _legCard(_after, places, dayScope),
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
