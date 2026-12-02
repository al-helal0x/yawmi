// OWNER: Member 5. Manual sleep entry / edit.
import 'package:flutter/material.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'sleep_logic.dart';
import 'sleep_strings.dart';

Future<void> showSleepForm(BuildContext context, {SleepLog? log}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _SleepForm(log: log),
  );
}

class _SleepForm extends StatefulWidget {
  const _SleepForm({this.log});
  final SleepLog? log;
  @override
  State<_SleepForm> createState() => _SleepFormState();
}

class _SleepFormState extends State<_SleepForm> {
  late DateTime _end = (widget.log?.sleepEnd ?? _defaultEnd()).toLocal();
  late DateTime _start = (widget.log?.sleepStart ?? _end.subtract(const Duration(hours: 7))).toLocal();
  late int? _quality = widget.log?.quality;
  late final TextEditingController _notes = TextEditingController(text: widget.log?.notes ?? '');
  String? _err;

  static DateTime _defaultEnd() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day, n.hour, (n.minute ~/ 5) * 5);
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (d == null || !mounted) return null;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Future<void> _save() async {
    if (!_end.isAfter(_start)) {
      setState(() => _err = SleepStrings.endBeforeStart);
      return;
    }
    if (_end.difference(_start) > const Duration(hours: 24)) {
      setState(() => _err = SleepStrings.tooLong);
      return;
    }
    final notes = _notes.text.trim();
    final l = widget.log;
    if (l == null) {
      await repoOf<SleepLog>().upsert(SleepLog.create(
        sleepStart: _start.toUtc(),
        sleepEnd: _end.toUtc(),
        quality: _quality,
        notes: notes.isEmpty ? null : notes,
      ));
    } else {
      await repoOf<SleepLog>().upsert(l.copyWithJson({
        'sleep_start': _start.toUtc().toIso8601String(),
        'sleep_end': _end.toUtc().toIso8601String(),
        'quality': _quality,
        'notes': notes.isEmpty ? null : notes,
      }));
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(SleepStrings.deleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(SleepStrings.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(SleepStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await repoOf<SleepLog>().softDelete(widget.log!.id);
    if (mounted) Navigator.of(context).pop();
  }

  String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}  ${hhmm(d)}';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.log == null ? SleepStrings.addManual : SleepStrings.editManual, style: Theme.of(context).textTheme.titleMedium),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bedtime_outlined),
              title: const Text(SleepStrings.fieldStart),
              subtitle: Text(_fmt(_start)),
              onTap: () async {
                final v = await _pick(_start);
                if (v != null) setState(() => _start = v);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.wb_sunny_outlined),
              title: const Text(SleepStrings.fieldEnd),
              subtitle: Text(_fmt(_end)),
              onTap: () async {
                final v = await _pick(_end);
                if (v != null) setState(() => _end = v);
              },
            ),
            const Text(SleepStrings.fieldQuality),
            Wrap(spacing: 6, children: [
              for (var i = 1; i <= 5; i++)
                ChoiceChip(
                  label: Text('$i · ${SleepStrings.qualities[i - 1]}'),
                  selected: _quality == i,
                  onSelected: (s) => setState(() => _quality = s ? i : null),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(
                labelText: SleepStrings.fieldNotes,
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
            if (_err != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_err!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text(SleepStrings.save)),
            if (widget.log != null)
              TextButton(
                onPressed: _delete,
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                child: const Text(SleepStrings.delete),
              ),
          ],
        ),
      ),
    );
  }
}
