// OWNER: Member 4. The «تأخرت» sheet (contracts/today_v2.md §3): how long, preview, «ثابت/مرن», «طبّق».
// Nothing is written before «طبّق».
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/theme.dart';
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
      // screen 18: a floating white card over a darkened page
      backgroundColor: Colors.transparent,
      barrierColor: kInk.withAlpha(179),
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

  /// One of the four equal choices of how long.
  Widget _choice(String label, int? value) {
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    final selected = _preset == value;
    final radius = BorderRadius.circular(kButtonRadius);
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? (light ? kBrandLight : theme.colorScheme.primaryContainer) : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: selected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant, width: selected ? 2 : 1),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: () => setState(() => _preset = value),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected ? (light ? theme.colorScheme.primary : theme.colorScheme.onPrimaryContainer) : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    final muted = theme.colorScheme.onSurfaceVariant;
    final plan = ref.watch(dayPlanProvider(toIsoDate(widget.date))).valueOrNull;
    final events = ref.watch(eventsProvider).valueOrNull;
    final lateShift = ref.watch(lateShiftProvider);
    if (plan == null || events == null || lateShift == null) return Container(height: 120, color: Theme.of(context).colorScheme.surface);

    final nowMin = minuteOfDay(widget.date, DateTime.now());
    final items = lateItems(plan.blocks, events);
    final input = lateInput(widget.date, items, _flipped);
    final delay = _delay;
    final result = delay == null ? null : lateShift(input, nowMin, delay);
    final changes = result?.changes ?? const <LateChange>[];
    final newTimes = {for (final c in changes) c.id: c};
    final noFit = {...?result?.noFit};
    String range(int start, int end) => '${minuteLabel(start)} – ${minuteLabel(end)}';

    final small = TextStyle(fontSize: 13, color: muted);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Material(
          color: light ? Colors.white : theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 20, 16, 20), children: [
            const Text(ScheduleStrings.lateTitle, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(children: [
              for (final p in _presets) ...[
                _choice(ScheduleStrings.duration2(p), p),
                const SizedBox(width: 8),
              ],
              _choice(ScheduleStrings.lateOther, null),
            ]),
            if (_preset == null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextField(
                  controller: _other,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: ScheduleStrings.lateOtherHint, isDense: true, border: OutlineInputBorder()),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            const SizedBox(height: 12),
            const Text(ScheduleStrings.latePreview, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            for (var k = 0; k < items.length; k++)
              if (!items[k].done && input[k].end > nowMin)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 46),
                  child: Row(children: [
                    Expanded(child: Text(items[k].block.title, style: const TextStyle(fontSize: 14))),
                    const SizedBox(width: 8),
                    Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(
                        newTimes[items[k].id] != null
                            ? ScheduleStrings.lateMoved(range(input[k].start, input[k].end), range(newTimes[items[k].id]!.start, newTimes[items[k].id]!.end))
                            : input[k].fixed
                                ? minuteLabel(input[k].start)
                                : ScheduleStrings.lateSame(minuteLabel(input[k].start)),
                        style: small,
                      ),
                      if (noFit.contains(items[k].id)) Text(ScheduleStrings.lateNoRoom, style: small),
                    ]),
                    const SizedBox(width: 4),
                    // the person can turn «ثابت/مرن» over, for this time only
                    TextButton(
                      style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 8), textStyle: const TextStyle(fontSize: 13)),
                      onPressed: _busy ? null : () => setState(() => _flipped.contains(items[k].id) ? _flipped.remove(items[k].id) : _flipped.add(items[k].id)),
                      child: Text(input[k].fixed ? ScheduleStrings.lateFixed : ScheduleStrings.lateFlexible),
                    ),
                  ]),
                ),
            if (result != null && changes.isEmpty) const Text(ScheduleStrings.lateNoChange),
            if (_failed) const Text(ScheduleStrings.saveRetry),
            const SizedBox(height: 8),
            Text(ScheduleStrings.lateNote, style: small),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: FilledButton(
                  key: const Key('late-apply'),
                  style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
                  onPressed: _busy || changes.isEmpty ? null : () => _apply(items, changes),
                  child: const Text(ScheduleStrings.lateApply),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    backgroundColor: light ? kFill : theme.colorScheme.surfaceContainerHighest,
                    foregroundColor: theme.colorScheme.onSurface,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(ScheduleStrings.cancel),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
