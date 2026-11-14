// OWNER: Member 4. One-off event form; also used to move a routine block for a single day (exception).
import 'package:flutter/material.dart';

import '../../core/ui/picker_field.dart';
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'schedule_strings.dart';

/// [exceptionFor]: when given, the new event replaces that routine block for [date] (is_exception = true).
Future<void> showEventForm(BuildContext context, {required DateTime date, ResolvedBlock? exceptionFor}) {
  return Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => _EventForm(date: date, exceptionFor: exceptionFor)));
}

class _EventForm extends StatefulWidget {
  const _EventForm({required this.date, this.exceptionFor});
  final DateTime date;
  final ResolvedBlock? exceptionFor;
  @override
  State<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<_EventForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title;
  late BlockKind _kind;
  late TimeOfDay _start;
  late TimeOfDay _end;
  String? _error;

  @override
  void initState() {
    super.initState();
    final b = widget.exceptionFor;
    _title = TextEditingController(text: b?.title ?? '');
    _kind = b?.kind ?? BlockKind.other;
    _start = b != null ? TimeOfDay(hour: b.start.hour, minute: b.start.minute) : const TimeOfDay(hour: 9, minute: 0);
    _end = b != null ? TimeOfDay(hour: b.end.hour, minute: b.end.minute) : const TimeOfDay(hour: 10, minute: 0);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  DateTime _at(TimeOfDay t) => DateTime(widget.date.year, widget.date.month, widget.date.day, t.hour, t.minute);

  Future<void> _pick(bool start) async {
    final t = await showTimePicker(context: context, initialTime: start ? _start : _end);
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = _at(_start);
    final e = _at(_end);
    if (!e.isAfter(s)) {
      setState(() => _error = ScheduleStrings.endBeforeStart);
      return;
    }
    await repoOf<CalEvent>().upsert(CalEvent.create(
      title: _title.text.trim(),
      kind: _kind,
      startsAt: s,
      endsAt: e,
      routineId: widget.exceptionFor?.routineId,
      isException: widget.exceptionFor?.routineId != null,
      placeId: widget.exceptionFor?.placeId,
    ));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.exceptionFor == null ? ScheduleStrings.addEvent : ScheduleStrings.editToday), actions: [
        TextButton(onPressed: _save, child: const Text(ScheduleStrings.save)),
      ]),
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
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _pick(true), child: Text('${ScheduleStrings.startsAt}: ${_start.format(context)}'))),
            const SizedBox(width: 12),
            Expanded(child: OutlinedButton(onPressed: () => _pick(false), child: Text('${ScheduleStrings.endsAt}: ${_end.format(context)}'))),
          ]),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        ]),
      ),
    );
  }
}
