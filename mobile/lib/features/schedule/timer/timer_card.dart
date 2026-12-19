// OWNER: Member 4. Timer card (top of the Today screen) and the in-page "start" panel (contracts/phase4_timer_habit.md §1).
// No notifications: a phase change or reaching the planned time shows here while the app is open.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/enums.dart';
import '../../../shared/theme.dart';
import '../schedule_strings.dart';
import '../timer_strings.dart';
import 'timer_controller.dart';
import 'timer_engine.dart';
import 'timer_logic.dart';

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Shown only while a session exists. Refreshes every second while the page is visible and the app is in front.
class TimerCard extends ConsumerStatefulWidget {
  const TimerCard({super.key});

  @override
  ConsumerState<TimerCard> createState() => _TimerCardState();
}

class _TimerCardState extends ConsumerState<TimerCard> with WidgetsBindingObserver {
  Timer? _tick;
  bool _pageVisible = true;
  bool _appInFront = true;
  String? _hint;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // false while another tab / page covers this one (`valuesOf` exists only in newer Flutter; `of` works in both)
    // ignore: deprecated_member_use
    _pageVisible = TickerMode.of(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appInFront = state == AppLifecycleState.resumed;
    if (_appInFront && mounted) setState(() {}); // the clock moved while we were away
  }

  void _syncTick(bool hasSession) {
    final run = hasSession && _pageVisible && _appInFront;
    if (run && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!run && _tick != null) {
      _tick!.cancel();
      _tick = null;
    }
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _stop({DateTime? at}) async {
    try {
      final minutes = await ref.read(timerControllerProvider.notifier).stop(at: at);
      if (minutes > 0) _say(TimerStrings.saved(ScheduleStrings.duration2(minutes))); // 0 minutes: nothing is said
    } catch (_) {
      _say(TimerStrings.saveRetry);
    }
  }

  Future<void> _pickEnd(TimerSession s) async {
    final now = DateTime.now();
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: now.hour, minute: now.minute));
    if (t == null || !mounted) return;
    final end = resolveEndTime(s.startedAt, DateTime.now(), t.hour, t.minute);
    if (end == null) {
      setState(() => _hint = TimerStrings.endOutOfRange);
      return;
    }
    setState(() => _hint = null);
    await _stop(at: end);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(timerControllerProvider).session;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncTick(s != null);
    });
    if (s == null) return const SizedBox.shrink();
    final now = DateTime.now();
    final theme = Theme.of(context);
    final stale = isStaleSession(s.startedAt, now);

    final body = <Widget>[];
    final actions = <Widget>[];
    if (stale) {
      body.add(Text(TimerStrings.oldSession(_hhmm(s.startedAt)), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)));
      body.add(const Padding(padding: EdgeInsets.only(top: 4), child: Text(TimerStrings.chooseEnd)));
      if (_hint != null) body.add(Padding(padding: const EdgeInsets.only(top: 4), child: Text(_hint!, style: theme.textTheme.bodySmall)));
      actions.addAll([
        FilledButton.tonal(onPressed: () => _pickEnd(s), child: const Text(TimerStrings.pickEnd)),
        TextButton(onPressed: () => ref.read(timerControllerProvider.notifier).cancel(), child: const Text(TimerStrings.cancel)),
      ]);
    } else {
      final elapsed = s.elapsedS(now);
      body.add(Text(formatClock(elapsed),
          style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, fontFeatures: const [FontFeature.tabularFigures()])));
      body.add(Text(s.title, style: theme.textTheme.titleSmall));
      if (s.mode == TimerMode.pomodoro) {
        final p = pomodoroPhase(elapsed);
        body.add(Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('${p.isFocus ? TimerStrings.focus : TimerStrings.rest} · ${TimerStrings.cycle(p.cycle)} · ${TimerStrings.remaining(formatClock(p.remainingS))}'),
        ));
      } else if (s.mode.hasPlan) {
        final plan = planState(s.plannedMin ?? 0, elapsed);
        body.add(Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(plan.reached ? TimerStrings.planReached : TimerStrings.remaining(formatClock(plan.remainingS))),
        ));
      }
      actions.addAll([
        FilledButton(onPressed: () => _stop(), child: const Text(TimerStrings.stopAndSave)),
        TextButton(onPressed: () => ref.read(timerControllerProvider.notifier).cancel(), child: const Text(TimerStrings.cancel)),
      ]);
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.timer_outlined, color: kBrand),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ...body,
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: actions),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The four ways to start, inside the page (no dialog). [goalId] null = a free session without a goal.
class TimerStartPanel extends ConsumerStatefulWidget {
  const TimerStartPanel({super.key, required this.gapMin, this.goalId, this.title, this.domain = GoalDomain.other});

  /// Usable minutes of the gap (0 = no "whole gap" mode).
  final int gapMin;
  final String? goalId;
  final String? title;
  final GoalDomain domain;

  @override
  ConsumerState<TimerStartPanel> createState() => _TimerStartPanelState();
}

class _TimerStartPanelState extends ConsumerState<TimerStartPanel> {
  final TextEditingController _minutes = TextEditingController();
  String? _hint;

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _go(TimerMode mode, {int? plannedMin}) {
    return ref.read(timerControllerProvider.notifier).start(
          mode: mode,
          title: widget.title ?? TimerStrings.freeSessionTitle,
          plannedMin: plannedMin,
          goalId: widget.goalId,
          domain: widget.domain,
        );
  }

  void _goMinutes() {
    final v = parsePlannedMinutes(_minutes.text);
    if (v == null) {
      setState(() => _hint = TimerStrings.minutesRange(kMinPlannedMin, kMaxPlannedMin));
      return;
    }
    setState(() => _hint = null);
    _go(TimerMode.minutes, plannedMin: v);
  }

  @override
  Widget build(BuildContext context) {
    final running = ref.watch(timerControllerProvider).session != null;
    if (running) return const Padding(padding: EdgeInsets.only(top: 8), child: Text(TimerStrings.busy));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.gapMin > 0)
          OutlinedButton(onPressed: () => _go(TimerMode.wholeGap, plannedMin: widget.gapMin), child: Text(TimerStrings.wholeGap(widget.gapMin))),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _minutes,
                keyboardType: TextInputType.number,
                onSubmitted: (_) => _goMinutes(),
                onChanged: (_) {
                  if (_hint != null) setState(() => _hint = null);
                },
                decoration: InputDecoration(
                  labelText: TimerStrings.customMinutes,
                  hintText: TimerStrings.minutesHint,
                  isDense: true,
                  border: const OutlineInputBorder(),
                  helperText: _hint,
                  helperMaxLines: 2,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(onPressed: _goMinutes, child: const Text(TimerStrings.start)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: () => _go(TimerMode.pomodoro), child: const Text(TimerStrings.pomodoro)),
            OutlinedButton(onPressed: () => _go(TimerMode.free), child: const Text(TimerStrings.free)),
          ]),
        ),
      ]),
    );
  }
}
