// OWNER: Member 4. /today — prayer strip, timeline of blocks, free-gap cards with suggestions, today's activities.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/shell_strings.dart';
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/theme.dart';
import '../../shared/time_utils.dart';
import '../goals/suggest_for_gap.dart'; // Member 5 owns the logic; we only call it
import '../prayer/prayer_providers.dart';
import '../prayer/prayer_strip.dart';
import '../quran/ward/quran_ward_providers.dart';
import '../settings/settings_providers.dart';
import 'engine/sleep_targets.dart' show hasBedtimeTarget;
import 'day_blocks.dart';
import 'day_steps_card.dart';
import 'day_tasks_card.dart';
import 'engine/compute_gaps.dart';
import 'engine/ledger.dart';
import 'engine/prayer_blocks.dart';
import 'engine/resolve_routines.dart' show baselineWindow, anchorLabel;
import 'event_form.dart';
import 'now_and_next_card.dart';
import 'now_and_next_view.dart';
import 'quran_ward_card.dart';
import 'routine_logic.dart';
import 'schedule_providers.dart';
import 'schedule_strings.dart';
import 'tasks_panel_logic.dart';
import 'timer/timer_card.dart';
import 'timer_strings.dart';
import 'today_view_logic.dart';

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({super.key, this.openNew = false});

  /// `/today?new=1`: open the existing event form once, then drop `new` from the address.
  final bool openNew;

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends ConsumerState<TodayPage> {
  @override
  void initState() {
    super.initState();
    if (widget.openNew) _openNewEvent();
  }

  @override
  void didUpdateWidget(TodayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openNew && !oldWidget.openNew) _openNewEvent();
  }

  void _openNewEvent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final n = DateTime.now();
      final today = DateTime(n.year, n.month, n.day);
      ref.read(selectedDateProvider.notifier).state = today;
      context.go('/today'); // a rebuild or "back" must not open the form again
      showEventForm(context, date: today); // cancelling writes nothing
    });
  }

  @override
  Widget build(BuildContext context) {
    final date = ref.watch(selectedDateProvider);
    final iso = toIsoDate(date);
    final plan = ref.watch(dayPlanProvider(iso));
    final tomorrowPrayer = ref.watch(prayerDayProvider(toIsoDate(DateTime(date.year, date.month, date.day + 1)))).valueOrNull;
    final now = DateTime.now();
    final isToday = toIsoDate(now) == iso;

    return Scaffold(
      appBar: AppBar(
        title: Text(isToday ? ScheduleStrings.today : ScheduleStrings.dateLabel(date)),
        actions: [
          IconButton(tooltip: 'اليوم السابق', icon: const Icon(Icons.chevron_right), onPressed: () => ref.read(selectedDateProvider.notifier).state = DateTime(date.year, date.month, date.day - 1)),
          IconButton(tooltip: 'اليوم التالي', icon: const Icon(Icons.chevron_left), onPressed: () => ref.read(selectedDateProvider.notifier).state = DateTime(date.year, date.month, date.day + 1)),
          IconButton(tooltip: ScheduleStrings.addEvent, icon: const Icon(Icons.add), onPressed: () => showEventForm(context, date: date)),
          IconButton(tooltip: ShellStrings.settings, icon: const Icon(Icons.settings_outlined), onPressed: () => context.push('/settings')),
        ],
      ),
      body: plan.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (p) => _Body(plan: p, tomorrowPrayer: tomorrowPrayer, isToday: isToday),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.plan, required this.tomorrowPrayer, required this.isToday});
  final DayPlan plan;
  final PrayerDay? tomorrowPrayer;
  final bool isToday;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  /// "اعرض اليوم كاملاً" (today only; any other date is always shown in full).
  bool _full = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _scheduleTick();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// The short view moves on as blocks end.
  void _scheduleTick() {
    _tick?.cancel();
    _tick = Timer(untilNextMinute(DateTime.now()), () {
      if (!mounted) return;
      setState(() {});
      _scheduleTick();
    });
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final tomorrowPrayer = widget.tomorrowPrayer;
    final isToday = widget.isToday;
    final settings = ref.watch(effectiveSettingsProvider);
    final dayTasks = ref.watch(dayTasksProvider);
    final goals = ref.watch(scheduleGoalsProvider).valueOrNull ?? const <Goal>[];
    final activities = ref.watch(scheduleActivitiesProvider).valueOrNull ?? const <Activity>[];
    final weekStart = weekStartFor(plan.date, settings.weekStartDay);
    final activeGoals = goals.where((g) => g.active && g.deletedAt == null).toList();
    final events = ref.watch(eventsProvider).valueOrNull ?? const <CalEvent>[];
    final anchors = {
      for (final e in events)
        if (e.anchorPrayer != null && e.deletedAt == null) e.id: anchorLabel(e.anchorPrayer!, e.anchorOffsetMin),
    };
    final routines = ref.watch(routinesProvider).valueOrNull ?? const <Routine>[];
    final bedtime = dayBounds(plan.date, plan.prayer, settings).end;
    final showBedtime = hasBedtimeTarget(settings);
    // learned average (rule L): "planned 20:10 · average 20:07" when the shown end differs from the baseline plan
    String? learnedOf(ResolvedBlock b) {
      if (b.routineId == null || b.eventId != null) return null;
      final r = routines.where((x) => x.id == b.routineId).firstOrNull;
      final base = r == null ? null : baselineWindow(r, plan.date, plan.prayer);
      if (base == null) return null;
      return learnedLabel(base.end, b.end.difference(base.end).inMinutes);
    }

    // Timeline = blocks + gaps ordered by start.
    final items = <({DateTime start, DateTime end, String id, Widget w})>[
      for (final b in plan.blocks) (start: b.start, end: b.end, id: 'b|${b.start}|${b.end}|${b.routineId}|${b.eventId}|${b.title}', w: _BlockTile(block: b, date: plan.date, goals: activeGoals, activities: activities, weekStart: weekStart, margin: settings.safetyMarginPct, anchor: anchors[b.eventId], learned: learnedOf(b), prayer: plan.prayer, routine: routines.where((x) => x.id == b.routineId).firstOrNull)),
      for (final g in plan.gaps) (start: g.start, end: g.end, id: 'g|${g.start}|${g.end}', w: _GapCard(gap: g, goals: activeGoals, activities: activities, weekStart: weekStart)),
    ]..sort((a, b) => a.start.compareTo(b.start));

    final dayActs = activities.where((a) => a.deletedAt == null && toIsoDate(a.startedAt.toLocal()) == toIsoDate(plan.date)).toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));

    if (isToday && !_full) {
      final now = DateTime.now();
      final ideas = ref.watch(scheduleIdeasProvider).valueOrNull ?? const <Idea>[];
      final showWard = wardNeedsYou(ref.watch(quranWardProvider(toIsoDate(now))).valueOrNull);
      // a task ticked today keeps the panel, so that the tick can be undone
      final showTasks = orderOpenTasks(ideas, plan.date).isNotEmpty || doneToday(ideas, plan.date).isNotEmpty;
      final rest = restOfDay(items, now, startOf: (i) => i.start, endOf: (i) => i.end);
      final seen = <String, int>{};
      Key keyOf(String id) {
        final n = seen[id] = (seen[id] ?? 0) + 1;
        return ValueKey('$id#$n'); // sibling keys must stay unique
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const TimerCard(),
          NowAndNextCard(plan: plan),
          DayStepsCard(key: const ValueKey('steps'), plan: plan),
          if (showWard || showTasks) const _SectionTitle(ScheduleStrings.needsYou, key: ValueKey('needs')),
          if (showWard) const QuranWardCard(key: ValueKey('ward')),
          if (dayTasks != null)
            DayTasksCard(key: const ValueKey('tasks'), day: plan.date, dayTasks: dayTasks)
          else if (showTasks)
            _TasksPanel(key: const ValueKey('tasks'), day: plan.date),
          const _SectionTitle(ScheduleStrings.restOfDay, key: ValueKey('restTitle')),
          Column(
            key: const ValueKey('rest'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final it in rest) KeyedSubtree(key: keyOf(it.id), child: it.w)],
          ),
          OutlinedButton(
            key: const ValueKey('full'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => setState(() => _full = true),
            child: const Text(ScheduleStrings.showFullDay),
          ),
        ]),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        if (isToday)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: () => setState(() => _full = false), child: const Text(ScheduleStrings.showShortDay)),
          ),
        const TimerCard(),
        if (isToday) NowAndNextCard(plan: plan),
        if (isToday) DayStepsCard(plan: plan),
        if (isToday) const QuranWardCard(),
        PrayerStrip(day: plan.prayer, tomorrow: tomorrowPrayer),
        const SizedBox(height: 14),
        Row(children: [
          _Chip(icon: Icons.hourglass_empty, text: '${ScheduleStrings.free}: ${ScheduleStrings.duration2(plan.freeUsableMin)}', color: kBlockColors[BlockKind.free]!),
          const SizedBox(width: 8),
          if (plan.commuteMin > 0) _Chip(icon: Icons.directions_bus_outlined, text: '${ScheduleStrings.commute}: ${ScheduleStrings.duration2(plan.commuteMin)}', color: kBlockColors[BlockKind.commute]!),
        ]),
        const SizedBox(height: 10),
        _LedgerCard(ledger: plan.ledger),
        if (isToday) ...[
          const SizedBox(height: 10),
          if (dayTasks == null) _TasksPanel(day: plan.date) else DayTasksCard(day: plan.date, dayTasks: dayTasks),
        ],
        const SizedBox(height: 14),
        if (countedBlocks(plan.blocks) == 0)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                const Icon(Icons.event_available_outlined, size: 40),
                const SizedBox(height: 8),
                const Text(ScheduleStrings.noBlocks, style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text(ScheduleStrings.noBlocksHint, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton.tonal(onPressed: () => context.go('/routines'), child: const Text(ScheduleStrings.addRoutine)),
              ]),
            ),
          ),
        for (final it in items) it.w,
        if (showBedtime)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bedtime_outlined, color: kBrand),
            title: const Text(ScheduleStrings.bedtimeMark),
            trailing: Text(_hhmm(bedtime), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        if (dayActs.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(ScheduleStrings.todayActivities, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          for (final a in dayActs)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(a.status == ActivityStatus.done ? Icons.check_circle : Icons.play_circle_outline, color: kBrand),
              title: Text(a.title),
              subtitle: Text('${a.domain.labelAr} · ${ScheduleStrings.duration2(a.durationMin)}'),
              trailing: a.status == ActivityStatus.done
                  ? null
                  : TextButton(onPressed: () => repoOf<Activity>().upsert(a.copyWithJson({'status': ActivityStatus.done.wire})), child: const Text(ScheduleStrings.markDone)),
            ),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Chip(avatar: Icon(icon, size: 16, color: color), label: Text(text), visualDensity: VisualDensity.compact);
}

class _BlockTile extends StatelessWidget {
  const _BlockTile({required this.block, required this.date, required this.goals, required this.activities, required this.weekStart, required this.margin, this.anchor, this.learned, required this.prayer, this.routine});
  final ResolvedBlock block;
  final DateTime date;
  final List<Goal> goals;
  final List<Activity> activities;
  final DateTime weekStart;
  final int margin;

  /// "الفجر + 15" when the event is tied to a prayer time.
  final String? anchor;

  /// "المخطط 20:10 · المتوسط 20:07" (learned finish time), null when there is no shift.
  final String? learned;
  final PrayerDay prayer;
  final Routine? routine;

  @override
  Widget build(BuildContext context) {
    final color = kBlockColors[block.kind] ?? kBlockColors[BlockKind.other]!;
    final isCommute = block.kind == BlockKind.commute;
    final minutes = block.end.difference(block.start).inMinutes;
    final usable = (minutes * (100 - margin)) ~/ 100;
    // Commute companion goal first, otherwise any active goal.
    final companion = goals.where((g) => g.id == block.companionGoalId).toList();
    final suggestions = isCommute && usable >= 15
        ? suggestForGap(gapMin: usable, goals: companion.isNotEmpty ? companion : goals, activities: activities, weekStart: weekStart, now: DateTime.now())
        : const <Suggestion>[];

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 6, color: color),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(block.title, style: const TextStyle(fontWeight: FontWeight.w700))),
                  // a generated prayer block is computed, not stored: there is nothing to edit on it
                  if (block is! GeneratedPrayerBlock) PopupMenuButton<String>(
                    onSelected: (v) => _onMenu(context, v),
                    itemBuilder: (_) => [
                      if (block.routineId != null && block.eventId == null) ...[
                        // a trip leg follows its routine: no "finished" of its own (nothing to learn from it)
                        if (routine?.anchorRoutineId == null) ...const [
                          PopupMenuItem(value: 'doneNow', child: Text(ScheduleStrings.finishedNow)),
                          PopupMenuItem(value: 'doneAt', child: Text(ScheduleStrings.finishedAt)),
                        ],
                        const PopupMenuItem(value: 'edit', child: Text(ScheduleStrings.editToday)),
                        const PopupMenuItem(value: 'skip', child: Text(ScheduleStrings.skipToday)),
                      ],
                      if (block.eventId != null) ...const [
                        PopupMenuItem(value: 'editEvent', child: Text(ScheduleStrings.editEvent)),
                        PopupMenuItem(value: 'done', child: Text(ScheduleStrings.markDone)),
                        PopupMenuItem(value: 'delete', child: Text(ScheduleStrings.delete)),
                      ],
                    ],
                  ),
                ]),
                Text('${_hhmm(block.start)} – ${_hhmm(block.end)} · ${block.kind.labelAr} · ${ScheduleStrings.duration2(minutes)}', style: Theme.of(context).textTheme.bodySmall),
                if (anchor != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(children: [
                      Icon(Icons.mosque_outlined, size: 13, color: color),
                      const SizedBox(width: 4),
                      Text(anchor!, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                if (learned != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(children: [
                      Icon(Icons.auto_graph, size: 13, color: color),
                      const SizedBox(width: 4),
                      Expanded(child: Text(learned!, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600))),
                      InkWell(onTap: () => _onMenu(context, 'reset'), child: const Padding(padding: EdgeInsets.all(4), child: Text(ScheduleStrings.resetLearning, style: TextStyle(fontSize: 11, decoration: TextDecoration.underline)))),
                    ]),
                  ),
                if (isCommute && usable >= 15) ...[
                  const SizedBox(height: 6),
                  Text(ScheduleStrings.investableCommute, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
                  for (final s in suggestions) _SuggestionRow(s: s, gapMin: usable),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _onMenu(BuildContext context, String v) async {
    switch (v) {
      case 'edit':
        await showEventForm(context, date: date, exceptionFor: block);
        break;
      case 'doneNow':
      case 'doneAt':
        final r = routine;
        if (r == null) break;
        var end = DateTime.now();
        if (v == 'doneAt') {
          final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: block.end.hour, minute: block.end.minute));
          if (t == null) break;
          end = DateTime(date.year, date.month, date.day, t.hour, t.minute);
          if (!end.isAfter(block.start)) end = end.add(const Duration(days: 1));
        }
        final occ = buildOccurrenceEvent(routine: r, date: date, prayer: prayer, actualStart: block.start, actualEnd: end);
        if (occ != null) {
          await repoOf<CalEvent>().upsert(occ);
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(ScheduleStrings.finishedSaved)));
        }
        break;
      case 'reset':
        final rr = routine;
        if (rr != null) {
          await repoOf<Routine>().upsert(rr.copyWithJson({'learn': false}));
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(ScheduleStrings.learningStopped)));
        }
        break;
      case 'editEvent':
        final ev = await repoOf<CalEvent>().get(block.eventId!);
        if (ev != null && context.mounted) await showEventForm(context, date: date, existing: ev);
        break;
      case 'skip':
        await repoOf<CalEvent>().upsert(CalEvent.create(
          title: block.title,
          kind: block.kind,
          startsAt: block.start,
          endsAt: block.end,
          status: EventStatus.skipped,
          routineId: block.routineId,
          isException: true,
        ));
        break;
      case 'done':
        final e = await repoOf<CalEvent>().get(block.eventId!);
        if (e != null) await repoOf<CalEvent>().upsert(e.copyWithJson({'status': EventStatus.done.wire}));
        break;
      case 'delete':
        await repoOf<CalEvent>().softDelete(block.eventId!);
        break;
    }
  }
}

class _GapCard extends StatelessWidget {
  const _GapCard({required this.gap, required this.goals, required this.activities, required this.weekStart});
  final Gap gap;
  final List<Goal> goals;
  final List<Activity> activities;
  final DateTime weekStart;

  @override
  Widget build(BuildContext context) {
    final color = kBlockColors[BlockKind.free]!;
    final suggestions = suggestForGap(gapMin: gap.usableMinutes, goals: goals, activities: activities, weekStart: weekStart, now: DateTime.now());
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: color.withAlpha(28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: color.withAlpha(110))),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.hourglass_bottom, size: 18, color: color),
            const SizedBox(width: 6),
            Text(ScheduleStrings.freeTime, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
            const Spacer(),
            Text('${_hhmm(gap.start)} – ${_hhmm(gap.end)}', style: Theme.of(context).textTheme.bodySmall),
          ]),
          const SizedBox(height: 2),
          Text(ScheduleStrings.gapMinutes(gap.usableMinutes, gap.minutes), style: Theme.of(context).textTheme.bodySmall),
          if (suggestions.isEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(ScheduleStrings.noSuggestions, style: Theme.of(context).textTheme.bodySmall))
          else
            for (final s in suggestions) _SuggestionRow(s: s, gapMin: gap.usableMinutes),
          _GapTimer(gapMin: gap.usableMinutes),
        ]),
      ),
    );
  }
}

/// A timer without a goal, started from the gap itself (the "حرّ" / minutes / pomodoro modes work without one).
class _GapTimer extends StatefulWidget {
  const _GapTimer({required this.gapMin});
  final int gapMin;
  @override
  State<_GapTimer> createState() => _GapTimerState();
}

class _GapTimerState extends State<_GapTimer> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextButton.icon(onPressed: () => setState(() => _open = !_open), icon: const Icon(Icons.timer_outlined), label: const Text(TimerStrings.startTimer)),
      if (_open) TimerStartPanel(gapMin: widget.gapMin),
    ]);
  }
}

class _SuggestionRow extends StatefulWidget {
  const _SuggestionRow({required this.s, required this.gapMin});
  final Suggestion s;

  /// Usable minutes of the gap the suggestion belongs to ("whole gap" mode).
  final int gapMin;
  @override
  State<_SuggestionRow> createState() => _SuggestionRowState();
}

class _SuggestionRowState extends State<_SuggestionRow> {
  bool _open = false;
  Suggestion get s => widget.s;

  Future<void> _start(BuildContext context) async {
    await repoOf<Activity>().upsert(Activity.create(
      goalId: s.goalId,
      title: s.title,
      domain: s.domain,
      startedAt: DateTime.now(),
      durationMin: s.minutes,
      status: ActivityStatus.planned,
    ));
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(ScheduleStrings.started)));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s.title} · ${ScheduleStrings.duration2(s.minutes)}', style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(s.reason, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            FilledButton.tonal(onPressed: () => setState(() => _open = !_open), child: const Text(TimerStrings.start)),
            TextButton(onPressed: () => _start(context), child: const Text(TimerStrings.quickDone)),
          ]),
        ]),
        if (_open) TimerStartPanel(gapMin: widget.gapMin, goalId: s.goalId, title: s.title, domain: s.domain),
      ]),
    );
  }
}

/// Phase 3 rule A: every minute of the day window in exactly one account.
class _LedgerCard extends StatelessWidget {
  const _LedgerCard({required this.ledger});
  final LedgerResult ledger;

  String _label(String account) {
    if (account == kMarginAccount) return ScheduleStrings.accountMargin;
    for (final k in BlockKind.values) {
      if (k.wire == account) return k.labelAr;
    }
    return account;
  }

  @override
  Widget build(BuildContext context) {
    if (ledger.windowMin == 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final rows = <(String, int)>[
      for (final e in ledger.accounts.entries) (_label(e.key), e.value),
      (ScheduleStrings.accountFree, ledger.freeMin),
      if (ledger.crumbsMin > 0) (ScheduleStrings.accountCrumbs, ledger.crumbsMin),
    ];
    return Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        title: Text(ScheduleStrings.ledgerTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(ScheduleStrings.duration2(ledger.windowMin)),
        children: [
          for (final r in rows)
            ListTile(dense: true, title: Text(r.$1), trailing: Text(ScheduleStrings.duration2(r.$2), style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

/// Phase 3 §8: today's tasks = `ideas` with kind='task'. Open ones: urgent (priority 3) first, then due today /
/// overdue, then the rest; ticking flips done/active; quick add by title.
class _TasksPanel extends ConsumerStatefulWidget {
  const _TasksPanel({super.key, required this.day});
  final DateTime day;
  @override
  ConsumerState<_TasksPanel> createState() => _TasksPanelState();
}

class _TasksPanelState extends ConsumerState<_TasksPanel> {
  static const _maxShown = 6;
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final t = quickTask(_ctrl.text);
    if (t == null) return;
    _ctrl.clear();
    await repoOf<Idea>().upsert(t);
  }

  Future<void> _toggle(Idea i) => repoOf<Idea>().upsert(i.copyWithJson(toggledStatusPatch(i)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ideas = ref.watch(scheduleIdeasProvider).valueOrNull ?? const <Idea>[];
    final open = orderOpenTasks(ideas, widget.day);
    final done = doneToday(ideas, widget.day);
    final todayIso = toIsoDate(widget.day);
    final shown = open.take(_maxShown).toList();

    Widget tile(Idea i, {required bool checked}) => CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: checked,
          onChanged: (_) => _toggle(i),
          title: Text(i.title, style: TextStyle(decoration: checked ? TextDecoration.lineThrough : null)),
          subtitle: !checked && (isUrgent(i) || isDueByToday(i, todayIso))
              ? Text(
                  [if (isUrgent(i)) ScheduleStrings.taskUrgent, if (isDueByToday(i, todayIso)) ScheduleStrings.taskDue].join(' · '),
                  style: TextStyle(color: isUrgent(i) ? theme.colorScheme.error : kBrand, fontSize: 12, fontWeight: FontWeight.w600),
                )
              : null,
        );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(ScheduleStrings.tasksTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            TextButton(onPressed: () => context.go('/tasks'), child: const Text(ScheduleStrings.tasksAll)),
          ]),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(),
                decoration: const InputDecoration(hintText: ScheduleStrings.taskHint, isDense: true, border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(tooltip: ScheduleStrings.taskAdd, onPressed: _add, icon: const Icon(Icons.add)),
          ]),
          const SizedBox(height: 4),
          if (shown.isEmpty && done.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text(ScheduleStrings.tasksEmpty)),
          for (final i in shown) tile(i, checked: false),
          if (open.length > _maxShown) Padding(padding: const EdgeInsets.only(top: 2), child: Text(ScheduleStrings.tasksMore(open.length - _maxShown), style: theme.textTheme.bodySmall)),
          for (final i in done) tile(i, checked: true),
        ]),
      ),
    );
  }
}
