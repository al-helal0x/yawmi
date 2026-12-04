// OWNER: Member 4. One-off event form. Phase 2: an event can be tied to a prayer time ("اربط بوقت الصلاة":
// prayer + offset in minutes, negative = before). The form stores the COMPUTED starts_at/ends_at of that day
// (the engine recomputes them on every display, the stored values are only a cache for reports and the server).
// Also used to move a routine block for a single day (exception) and to edit an existing event.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/prayer_logic.dart' show isFallbackPrayer;
import '../../core/ui/picker_field.dart';
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import '../prayer/prayer_providers.dart';
import '../settings/settings_logic.dart';
import 'engine/resolve_routines.dart';
import 'schedule_strings.dart';

/// [exceptionFor]: the new event replaces that routine block for [date] (is_exception = true).
/// [existing]: edit this event (its own date is used).
Future<void> showEventForm(BuildContext context, {required DateTime date, ResolvedBlock? exceptionFor, CalEvent? existing}) {
  return Navigator.of(context).push(MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => _EventForm(date: date, exceptionFor: exceptionFor, existing: existing),
  ));
}

class _EventForm extends ConsumerStatefulWidget {
  const _EventForm({required this.date, this.exceptionFor, this.existing});
  final DateTime date;
  final ResolvedBlock? exceptionFor;
  final CalEvent? existing;
  @override
  ConsumerState<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<_EventForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _offset;
  late final TextEditingController _duration;
  late DateTime _date;
  late BlockKind _kind;
  late TimeOfDay _start;
  late TimeOfDay _end;
  late bool _anchored;
  PrayerName _prayer = PrayerName.maghrib;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final b = widget.exceptionFor;
    _date = e != null ? DateTime(e.startsAt.toLocal().year, e.startsAt.toLocal().month, e.startsAt.toLocal().day) : widget.date;
    _title = TextEditingController(text: e?.title ?? b?.title ?? '');
    _kind = e?.kind ?? b?.kind ?? BlockKind.other;
    final s = e?.startsAt.toLocal() ?? b?.start;
    final en = e?.endsAt.toLocal() ?? b?.end;
    _start = s != null ? TimeOfDay(hour: s.hour, minute: s.minute) : const TimeOfDay(hour: 9, minute: 0);
    _end = en != null ? TimeOfDay(hour: en.hour, minute: en.minute) : const TimeOfDay(hour: 10, minute: 0);
    _anchored = e?.anchorPrayer != null;
    _prayer = e?.anchorPrayer ?? PrayerName.maghrib;
    _offset = TextEditingController(text: '${e?.anchorOffsetMin ?? 0}');
    final minutes = (s != null && en != null) ? en.difference(s).inMinutes : 30;
    _duration = TextEditingController(text: '${minutes > 0 ? minutes : 30}');
  }

  @override
  void dispose() {
    _title.dispose();
    _offset.dispose();
    _duration.dispose();
    super.dispose();
  }

  DateTime _at(TimeOfDay t) => DateTime(_date.year, _date.month, _date.day, t.hour, t.minute);

  Future<void> _pick(bool start) async {
    final t = await showTimePicker(context: context, initialTime: start ? _start : _end);
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  ({DateTime start, DateTime end})? _preview(PrayerDay? prayer) {
    final off = parseIntBounded(_offset.text, min: -600, max: 600);
    final dur = parseIntBounded(_duration.text, min: 1, max: 1440);
    if (prayer == null || off == null || dur == null) return null;
    return anchoredWindow(_date, prayer, _prayer, off, Duration(minutes: dur));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    DateTime s;
    DateTime e;
    if (_anchored) {
      final prayer = await ref.read(prayerDayProvider(toIsoDate(_date)).future);
      final w = _preview(prayer);
      if (w == null) {
        setState(() => _error = ScheduleStrings.invalid);
        return;
      }
      s = w.start;
      e = w.end;
    } else {
      s = _at(_start);
      e = _at(_end);
      if (!e.isAfter(s)) {
        setState(() => _error = ScheduleStrings.endBeforeStart);
        return;
      }
    }
    final off = _anchored ? (parseIntBounded(_offset.text, min: -600, max: 600) ?? 0) : 0;
    final repo = repoOf<CalEvent>();
    final ex = widget.existing;
    if (ex != null) {
      await repo.upsert(ex.copyWithJson({
        'title': _title.text.trim(),
        'kind': _kind.wire,
        'starts_at': s.toUtc().toIso8601String(),
        'ends_at': e.toUtc().toIso8601String(),
        'anchor_prayer': _anchored ? _prayer.wire : null,
        'anchor_offset_min': off,
      }));
    } else {
      await repo.upsert(CalEvent.create(
        title: _title.text.trim(),
        kind: _kind,
        startsAt: s,
        endsAt: e,
        routineId: widget.exceptionFor?.routineId,
        isException: widget.exceptionFor?.routineId != null,
        placeId: widget.exceptionFor?.placeId,
        anchorPrayer: _anchored ? _prayer : null,
        anchorOffsetMin: off,
      ));
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prayer = ref.watch(prayerDayProvider(toIsoDate(_date))).valueOrNull;
    final w = _anchored ? _preview(prayer) : null;
    final title = widget.existing != null
        ? ScheduleStrings.editEvent
        : (widget.exceptionFor == null ? ScheduleStrings.addEvent : ScheduleStrings.editToday);
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: [TextButton(onPressed: _save, child: const Text(ScheduleStrings.save))]),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: ScheduleStrings.title, border: OutlineInputBorder()),
            validator: (v) => (v ?? '').trim().isEmpty ? ScheduleStrings.required : null,
          ),
          const SizedBox(height: 14),
          PickerField<BlockKind>(label: ScheduleStrings.kind, value: _kind, options: BlockKind.values, labelOf: (k) => k.labelAr, onChanged: (k) => setState(() => _kind = k)),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(ScheduleStrings.anchorToPrayer),
            subtitle: const Text(ScheduleStrings.anchorHint),
            value: _anchored,
            onChanged: (v) => setState(() => _anchored = v),
          ),
          if (_anchored) ...[
            PickerField<PrayerName>(label: ScheduleStrings.prayer, value: _prayer, options: PrayerName.values, labelOf: (p) => p.labelAr, onChanged: (p) => setState(() => _prayer = p)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _offset,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: const InputDecoration(labelText: ScheduleStrings.offsetMin, border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
              validator: (v) => parseIntBounded(v, min: -600, max: 600) == null ? ScheduleStrings.invalid : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _duration,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: ScheduleStrings.durationMin, border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
              validator: (v) => parseIntBounded(v, min: 1, max: 1440) == null ? ScheduleStrings.invalid : null,
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  const Icon(Icons.schedule),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      w == null
                          ? '…'
                          : '${ScheduleStrings.resultTime}: ${_hhmm(w.start)} – ${_hhmm(w.end)}'
                              '${prayer != null && isFallbackPrayer(prayer) ? '  (${ScheduleStrings.approxTimes})' : ''}',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ]),
              ),
            ),
          ] else
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => _pick(true), child: Text('${ScheduleStrings.startsAt}: ${_start.format(context)}'))),
              const SizedBox(width: 12),
              Expanded(child: OutlinedButton(onPressed: () => _pick(false), child: Text('${ScheduleStrings.endsAt}: ${_end.format(context)}'))),
            ]),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: TextStyle(color: theme.colorScheme.error))),
        ]),
      ),
    );
  }
}
