// OWNER: Member 4. The «تأخرت» sheet (contracts/today_v2.md §3): how long, preview, «ثابت/مرن», «طبّق».
// Nothing is written before «طبّق».
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_logic.dart' show parseIntBounded;
import 'field/field_items.dart' show minuteOfDay;
import 'field/field_logic.dart' show minuteLabel;
import 'late_apply.dart';
import 'schedule_providers.dart';
import 'schedule_strings.dart';

Future<void> showLateSheet(BuildContext context, {required DateTime date}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _LateSheet(date: date),
    );

class _LateSheet extends ConsumerStatefulWidget {
  const _LateSheet({required this.date});
  final DateTime date;

  @override
  ConsumerState<_LateSheet> createState() => _LateSheetState();
}

class _LateSheetState extends ConsumerState<_LateSheet> {
  static const _presets = [10, 15, 30];
  final _other = TextEditingController();
  final Set<String> _flipped = {};

  /// null = «غيرها»: the typed number counts.
  int? _preset = 10;
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  int? get _delay => _preset ?? parseIntBounded(_other.text, min: 1, max: 180);

  Future<void> _apply(List<LateItem> items, List<LateChange> changes) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final stack = ref.read(nowUndoProvider.notifier); // read before the await: the sheet may be gone after it
    try {
      final undo = await applyLate(events: repoOf<CalEvent>(), date: widget.date, items: items, changes: changes);
      if (undo != null) stack.update((s) => [...s, undo]);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = ref.watch(dayPlanProvider(toIsoDate(widget.date))).valueOrNull;
    final events = ref.watch(eventsProvider).valueOrNull;
    final lateShift = ref.watch(lateShiftProvider);
    if (plan == null || events == null || lateShift == null) return const SizedBox(height: 120);

    final nowMin = minuteOfDay(widget.date, DateTime.now());
    final items = lateItems(plan.blocks, events);
    final input = lateInput(widget.date, items, _flipped);
    final delay = _delay;
    final result = delay == null ? null : lateShift(input, nowMin, delay);
    final changes = result?.changes ?? const <LateChange>[];
    final newTimes = {for (final c in changes) c.id: c};
    final noFit = {...?result?.noFit};
    String range(int start, int end) => '${minuteLabel(start)} – ${minuteLabel(end)}';

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
        Text(ScheduleStrings.lateTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final p in _presets) ChoiceChip(label: Text(ScheduleStrings.duration2(p)), selected: _preset == p, onSelected: (_) => setState(() => _preset = p)),
          ChoiceChip(label: const Text(ScheduleStrings.lateOther), selected: _preset == null, onSelected: (_) => setState(() => _preset = null)),
        ]),
        if (_preset == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextField(
              controller: _other,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: ScheduleStrings.lateOtherHint, isDense: true, border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
          ),
        const SizedBox(height: 8),
        for (var k = 0; k < items.length; k++)
          if (!items[k].done && input[k].end > nowMin)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(items[k].block.title),
              subtitle: Text([
                range(input[k].start, input[k].end),
                if (newTimes[items[k].id] != null) ScheduleStrings.lateNewTime(range(newTimes[items[k].id]!.start, newTimes[items[k].id]!.end)),
                if (noFit.contains(items[k].id)) ScheduleStrings.lateNoRoom,
              ].join('\n')),
              trailing: OutlinedButton(
                onPressed: _busy ? null : () => setState(() => _flipped.contains(items[k].id) ? _flipped.remove(items[k].id) : _flipped.add(items[k].id)),
                child: Text(input[k].fixed ? ScheduleStrings.lateFixed : ScheduleStrings.lateFlexible),
              ),
            ),
        if (result != null && changes.isEmpty) const Text(ScheduleStrings.lateNoChange),
        if (_failed) const Text(ScheduleStrings.saveRetry),
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('late-apply'),
          onPressed: _busy || changes.isEmpty ? null : () => _apply(items, changes),
          child: const Text(ScheduleStrings.lateApply),
        ),
      ]),
    );
  }
}
