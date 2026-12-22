// OWNER: Member 4. "Now and next" card at the top of the Today screen (contracts/phase4_prayer.md §8.1).
// The rule lives in engine/now_and_next.dart, the choice of texts in now_and_next_view.dart.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/models.dart';
import '../../shared/theme.dart';
import '../../shared/time_utils.dart';
import '../settings/settings_providers.dart';
import 'day_blocks.dart';
import 'engine/now_and_next.dart';
import 'field/field_panel.dart';
import 'now_and_next_view.dart';
import 'schedule_providers.dart';

class NowAndNextCard extends ConsumerStatefulWidget {
  const NowAndNextCard({super.key, required this.plan});
  final DayPlan plan;

  @override
  ConsumerState<NowAndNextCard> createState() => _NowAndNextCardState();
}

class _NowAndNextCardState extends ConsumerState<NowAndNextCard> with WidgetsBindingObserver {
  Timer? _timer;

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
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.schedule, color: kBrand),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (line1 != null) Text(line1, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              if (line2 != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(line2)),
              if (line3 != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(line3, style: theme.textTheme.bodySmall)),
              FieldSection(plan: plan, now: now),
            ]),
          ),
        ]),
      ),
    );
  }
}
