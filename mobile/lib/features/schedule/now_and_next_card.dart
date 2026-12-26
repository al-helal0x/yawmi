// OWNER: Member 4. "Now and next" card at the top of the Today screen (contracts/phase4_prayer.md §8.1).
// The rule lives in engine/now_and_next.dart, the choice of texts in now_and_next_view.dart.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/engine_types.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/theme.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'day_blocks.dart';
import 'day_tasks.dart';
import 'engine/now_and_next.dart';
import 'field/field_panel.dart';
import 'free_sheet.dart';
import 'late_sheet.dart';
import 'now_actions.dart';
import 'now_and_next_view.dart';
import 'schedule_providers.dart';
import 'schedule_strings.dart';

class NowAndNextCard extends ConsumerStatefulWidget {
  const NowAndNextCard({super.key, required this.plan});
  final DayPlan plan;

  @override
  ConsumerState<NowAndNextCard> createState() => _NowAndNextCardState();
}

class _NowAndNextCardState extends ConsumerState<NowAndNextCard> with WidgetsBindingObserver {
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleTick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    setState(() {}); // timers may have been paused in the background
    _scheduleTick();
  }

  void _scheduleTick() {
    _timer?.cancel();
    _timer = Timer(untilNextMinute(DateTime.now()), () {
      if (!mounted) return;
      setState(() {});
      _scheduleTick();
    });
  }

  /// Runs one write; a second tap while it runs is ignored.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(ScheduleStrings.saveRetry)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _act(Future<NowUndo?> Function() write) => _run(() async {
        final stack = ref.read(nowUndoProvider.notifier); // read before the await: the card may be gone after it
        final undo = await write();
        if (undo != null) stack.update((s) => [...s, undo]);
      });

  Future<void> _undo(TodayUndo undo) => _run(() async {
        final stack = ref.read(nowUndoProvider.notifier);
        await undo.undo(repoOf<CalEvent>());
        stack.update((s) => [for (final u in s) if (!identical(u, undo)) u]);
      });

  /// The three buttons share one row on the brand card (screen 17): the first is white, the others white-bordered.
  ButtonStyle get _primaryStyle => FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: kBrand,
        disabledBackgroundColor: Colors.white70,
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      );

  ButtonStyle get _borderStyle => OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white70,
        side: const BorderSide(color: Colors.white),
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: const TextStyle(fontSize: 14),
      );

  /// [block] = the running block, null in a gap; [canBeLate] = something is left today and `lateShift` is connected.
  Widget _actions(ResolvedBlock? block, Routine? routine, bool canBeLate) {
    // a trip leg follows its routine: no "finished" of its own
    final canFinish = block != null && (block.eventId != null || (routine != null && routine.anchorRoutineId == null));
    final date = widget.plan.date;
    final buttons = <Widget>[
      if (canFinish)
        FilledButton(
          key: const Key('now-done'),
          style: _primaryStyle,
          onPressed: _busy
              ? null
              : () => _act(() => finishBlock(events: repoOf<CalEvent>(), block: block, routine: routine, date: date, prayer: widget.plan.prayer, now: DateTime.now())),
          child: const Text(ScheduleStrings.markDone),
        ),
      if (canBeLate)
        OutlinedButton(
          key: const Key('now-late'),
          style: _borderStyle,
          onPressed: _busy ? null : () => showLateSheet(context, date: date),
          child: const Text(ScheduleStrings.lateButton),
        ),
      if (block != null)
        OutlinedButton(
          key: const Key('now-skip'),
          style: _borderStyle,
          onPressed: _busy ? null : () => _act(() => skipBlock(events: repoOf<CalEvent>(), block: block, date: date)),
          child: const Text(ScheduleStrings.nowSkip),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: buttons[i]),
        ],
      ]),
    );
  }

  Widget _undoRow(TodayUndo undo) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Expanded(child: Text(undo.label)),
          TextButton(
            key: const Key('now-undo'),
            style: TextButton.styleFrom(foregroundColor: Colors.white, disabledForegroundColor: Colors.white70, minimumSize: const Size(64, 44)),
            onPressed: _busy ? null : () => _undo(undo),
            child: const Text(ScheduleStrings.undo),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final settings = ref.watch(effectiveSettingsProvider);
    final routines = ref.watch(routinesProvider).valueOrNull ?? const <Routine>[];
    final now = DateTime.now();
    if (toIsoDate(now) != toIsoDate(plan.date)) return const SizedBox.shrink(); // the day changed while open

    final view = nowAndNextView(nowAndNext(
      now: now,
      blocks: plan.blocks,
      windowStart: plan.dayStart,
      windowEnd: plan.dayEnd,
      tripMarginMin: settings.tripMarginMin,
      safetyMarginPct: settings.safetyMarginPct,
      marginMinOf: routineMarginOf(routines),
    ));
    final line1 = view.line1;
    final line2 = view.line2;
    final line3 = view.line3;
    final block = currentActionBlock(plan.blocks, now, windowStart: plan.dayStart, windowEnd: plan.dayEnd);
    final routine = block == null ? null : routines.where((r) => r.id == block.routineId).firstOrNull;
    final canBeLate = ref.watch(lateShiftProvider) != null && plan.blocks.any((b) => b.end.isAfter(now));
    final rawFreeMin = ref.watch(dayTasksProvider) == null || ref.watch(freeOptionsProvider) == null
        ? null
        : freeMinutesNow(
            now: now,
            blocks: plan.blocks,
            windowStart: plan.dayStart,
            windowEnd: plan.dayEnd,
            tripMarginMin: settings.tripMarginMin,
            marginMinOf: routineMarginOf(routines),
          );
    // N is the usable time (after the safety margin), as on the web and on the gap cards.
    final usableMin = rawFreeMin == null ? 0 : rawFreeMin * (100 - settings.safetyMarginPct) ~/ 100;
    final freeMin = usableMin >= kMinFreeAskMin ? usableMin : null;
    final dateIso = toIsoDate(plan.date);
    final undos = ref.watch(nowUndoProvider).where((u) => u.dateIso == dateIso).toList();
    // whole minutes left of the running block, rounded up
    final leftMin = block == null ? 0 : (block.end.difference(now).inSeconds + 59) ~/ 60;
    const small = TextStyle(fontSize: 13, color: Colors.white);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(
          margin: EdgeInsets.zero,
          color: kBrand,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(leftMin > 0 ? ScheduleStrings.nowLeft(ScheduleStrings.duration2(leftMin)) : ScheduleStrings.nowLabel, style: small),
                if (line1 != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(line1, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white))),
                if (line2 != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(line2, style: small)),
                if (line3 != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(line3, style: small)),
                if (block != null || canBeLate) _actions(block, routine, canBeLate),
                if (freeMin != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton(
                      key: const Key('now-free'),
                      style: _borderStyle,
                      onPressed: () => showFreeSheet(context, minutes: freeMin),
                      child: Text(ScheduleStrings.freeAsk(freeMin)),
                    ),
                  ),
                if (undos.isNotEmpty) _undoRow(undos.last),
              ]),
            ),
          ),
        ),
        // the field-mode questions have their own white card under the brand one
        FieldSection(plan: plan, now: now),
      ]),
    );
  }
}
