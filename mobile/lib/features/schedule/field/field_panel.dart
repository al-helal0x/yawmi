// OWNER: Member 4. The field-mode part of the "now and next" card (contracts/phase4_field.md §4, §5, §8, docs/design/FIELD_MODE.md):
// ONE question at a time with ready buttons (two taps at most on the usual path), "تخطَّ", "ما فات", and the tasks of this
// moment. No notification, no dialog: everything happens inside the card. It works offline (written locally, synced later).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import '../../../shared/time_utils.dart';
import '../../settings/settings_providers.dart';
import '../routine_form.dart';
import '../schedule_providers.dart';
import 'field_items.dart';
import 'field_logic.dart';
import 'field_provider.dart';
import 'field_strings.dart';

enum _Mode { choose, endPlanned, other, outside, stepper }

class FieldSection extends ConsumerStatefulWidget {
  const FieldSection({super.key, required this.plan, required this.now});
  final DayPlan plan;
  final DateTime now;

  @override
  ConsumerState<FieldSection> createState() => _FieldSectionState();
}

class _FieldSectionState extends ConsumerState<FieldSection> {
  String? _picked; // a "ما فات" entry the person opened
  String? _modeRef; // the question the current mode belongs to
  _Mode _mode = _Mode.choose;
  int _stepValue = 0;
  int _stepLo = 0;
  int _stepHi = 0;
  EndChoice _endChoice = EndChoice.now; // for "other" / "outside"
  GoalDomain _domain = GoalDomain.other;
  final TextEditingController _title = TextEditingController();
  bool _busy = false;
  Routine? _offerRoutine;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _reset() {
    _mode = _Mode.choose;
    _endChoice = EndChoice.now;
    _domain = GoalDomain.other;
    _picked = null;
    _title.clear();
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, {bool quiet = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    var ok = false;
    try {
      await action();
      ok = true;
    } catch (_) {
      _say(FieldStrings.saveRetry);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          if (ok) _reset();
        });
      }
    }
    if (ok && !quiet) _say(FieldStrings.saved);
  }

  void _openStepper(int initial, int lo, int hi) {
    setState(() {
      _mode = _Mode.stepper;
      _stepLo = lo;
      _stepHi = hi;
      _stepValue = stepMinute(initial, 0, lo, hi);
    });
  }

  // ------------------------------------------------------------------ widgets

  Widget _chips(List<(String, VoidCallback?)> buttons) => Wrap(spacing: 8, runSpacing: 4, children: [
        for (final b in buttons) OutlinedButton(onPressed: _busy ? null : b.$2, child: Text(b.$1)),
      ]);

  Widget _stepper({required VoidCallback? onConfirm}) {
    Widget step(int d) => TextButton(onPressed: () => setState(() => _stepValue = stepMinute(_stepValue, d, _stepLo, _stepHi)), child: Text(FieldStrings.stepMinutes(d)));
    return Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      step(-10),
      step(-1),
      Text(minuteLabel(_stepValue), style: Theme.of(context).textTheme.titleMedium),
      step(1),
      step(10),
      if (onConfirm != null) FilledButton(onPressed: _busy ? null : onConfirm, child: const Text(FieldStrings.confirm)),
    ]);
  }

  Widget _skipButton(String ref) => TextButton(onPressed: _busy ? null : () => _run(() => ref0.read(fieldWriterProvider).skip(ref), quiet: true), child: const Text(FieldStrings.skip));

  // `ref` is a State member of ConsumerState; the alias keeps the long closures above readable
  WidgetRef get ref0 => ref;

  Widget _question(FieldQuestion q, FieldSnapshot snap, int nowMin) {
    final ctx = snap.contexts[q.ref];
    if (ctx == null) return const SizedBox.shrink();
    final day = snap.today;
    final writer = ref.read(fieldWriterProvider);
    switch (q.type) {
      case kQuestionWake:
        return _wrap(FieldStrings.askWake, null, [
          if (_mode == _Mode.stepper)
            _stepper(onConfirm: () => _run(() => writer.wake(ctx: ctx, wakeAt: atMinute(day, _stepValue))))
          else
            _chips([
              (FieldStrings.now, () => _run(() => writer.wake(ctx: ctx, wakeAt: widget.now))),
              (FieldStrings.atTime, () => _openStepper(nowMin, _item(snap, q.ref).wakeMin - 120, nowMin)),
            ]),
          _skipButton(q.ref),
        ]);
      case kQuestionPrayerDepart:
        final adhanMin = minuteOfDay(day, ctx.adhan ?? ctx.plannedStart!);
        return _wrap(FieldStrings.askDepart(ctx.title), null, [
          if (_mode == _Mode.stepper)
            _stepper(onConfirm: () => _run(() => writer.prayerDepart(ctx: ctx, departAt: atMinute(day, _stepValue))))
          else
            _chips([
              (FieldStrings.now, () => _run(() => writer.prayerDepart(ctx: ctx, departAt: widget.now))),
              for (final n in const [5, 10, 15])
                (FieldStrings.minutesBefore(n), () => _run(() => writer.prayerDepart(ctx: ctx, departAt: widget.now.subtract(Duration(minutes: n))))),
              (FieldStrings.atTime, () => _openStepper(nowMin, adhanMin, nowMin)),
              (FieldStrings.prayedAtHome, () => _run(() => writer.prayerDepart(ctx: ctx, home: true))),
            ]),
          _skipButton(q.ref),
        ]);
      case kQuestionPrayerDone:
        return _wrap(FieldStrings.askDone, FieldStrings.askDoneHint, [
          if (_mode == _Mode.stepper)
            _stepper(onConfirm: () => _run(() => writer.prayerDone(ctx: ctx, doneAt: atMinute(day, _stepValue))))
          else
            _chips([
              (FieldStrings.now, () => _run(() => writer.prayerDone(ctx: ctx, doneAt: widget.now))),
              (FieldStrings.atTime, () => _openStepper(nowMin, minuteOfDay(day, ctx.plannedStart!), nowMin)),
            ]),
          _skipButton(q.ref),
        ]);
      default:
        return _blockQuestion(q, ctx, snap, nowMin);
    }
  }

  FieldItem _item(FieldSnapshot snap, String ref) => snap.items.firstWhere((i) => i.ref == ref);

  Widget _wrap(String title, String? hint, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          if (hint != null) Text(hint, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          ...children,
        ]),
      );

  Widget _blockQuestion(FieldQuestion q, FieldContext ctx, FieldSnapshot snap, int nowMin) {
    final day = snap.today;
    final writer = ref.read(fieldWriterProvider);
    final prayer = widget.plan.prayer;
    final startMin = minuteOfDay(day, ctx.plannedStart!);
    final endMin = minuteOfDay(day, ctx.plannedEnd!);

    Future<void> commit(BlockAnswerKind kind, EndChoice choice, int? atEnd, {Goal? goal, String? title, GoalDomain domain = GoalDomain.other}) =>
        writer.answerBlock(ctx: ctx, answer: kind, endChoice: choice, atEndMin: atEnd, prayerOfDate: prayer, goal: goal, title: title, domain: domain);

    int? endAt() => _endChoice == EndChoice.at ? _stepValue : null;

    Widget endPicker() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(FieldStrings.endQuestion),
          Wrap(spacing: 8, children: [
            ChoiceChip(label: const Text(FieldStrings.now), selected: _endChoice == EndChoice.now, onSelected: (_) => setState(() => _endChoice = EndChoice.now)),
            ChoiceChip(
                label: Text(FieldStrings.atPlannedEnd(minuteLabel(endMin))),
                selected: _endChoice == EndChoice.plannedEnd,
                onSelected: (_) => setState(() => _endChoice = EndChoice.plannedEnd)),
            ChoiceChip(
                label: const Text(FieldStrings.atTime),
                selected: _endChoice == EndChoice.at,
                onSelected: (_) => setState(() {
                      _endChoice = EndChoice.at;
                      _stepLo = startMin + 1;
                      _stepHi = nowMin;
                      _stepValue = stepMinute(endMin, 0, _stepLo, _stepHi);
                    })),
          ]),
          if (_endChoice == EndChoice.at) _stepper(onConfirm: null),
        ]);

    final title = ctx.title;
    switch (_mode) {
      case _Mode.endPlanned:
        return _wrap(FieldStrings.askBlock(title), null, [
          const Text(FieldStrings.endQuestion),
          _chips([
            (FieldStrings.now, () => _run(() => commit(BlockAnswerKind.planned, EndChoice.now, null))),
            (FieldStrings.atPlannedEnd(minuteLabel(endMin)), () => _run(() => commit(BlockAnswerKind.planned, EndChoice.plannedEnd, null))),
            (FieldStrings.atTime, () => _openStepper(endMin, startMin + 1, nowMin)),
          ]),
          TextButton(onPressed: () => setState(() => _mode = _Mode.choose), child: const Text(FieldStrings.back)),
        ]);
      case _Mode.stepper:
        return _wrap(FieldStrings.askBlock(title), null, [
          const Text(FieldStrings.endQuestion),
          _stepper(onConfirm: () => _run(() => commit(BlockAnswerKind.planned, EndChoice.at, _stepValue))),
          TextButton(onPressed: () => setState(() => _mode = _Mode.endPlanned), child: const Text(FieldStrings.back)),
        ]);
      case _Mode.other:
        final goals = [for (final g in ref.watch(scheduleGoalsProvider).valueOrNull ?? const <Goal>[]) if (g.active) g];
        final routines = [for (final r in ref.watch(routinesProvider).valueOrNull ?? const <Routine>[]) if (r.active && r.id != ctx.routine?.id) r];
        final tasks = [for (final i in ref.watch(scheduleIdeasProvider).valueOrNull ?? const <Idea>[]) if (i.deletedAt == null && i.kind == IdeaKind.task && (i.status == IdeaStatus.inbox || i.status == IdeaStatus.active)) i];
        Widget group(String label, List<Widget> rows) => rows.isEmpty
            ? const SizedBox.shrink()
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: const EdgeInsets.only(top: 8), child: Text(label, style: Theme.of(context).textTheme.labelLarge)), ...rows]);
        Widget row(String text, VoidCallback onTap) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(text), onTap: _busy ? null : onTap);
        return _wrap(FieldStrings.askBlock(title), null, [
          endPicker(),
          if (goals.isEmpty && routines.isEmpty && tasks.isEmpty) const Text(FieldStrings.pickNothing),
          group(FieldStrings.pickGoal, [for (final g in goals) row(g.title, () => _run(() => commit(BlockAnswerKind.other, _endChoice, endAt(), goal: g)))]),
          group(FieldStrings.pickRoutine, [for (final r in routines) row(r.title, () => _run(() => commit(BlockAnswerKind.other, _endChoice, endAt(), title: r.title)))]),
          group(FieldStrings.pickTask, [for (final t in tasks) row(t.title, () => _run(() => commit(BlockAnswerKind.other, _endChoice, endAt(), title: t.title)))]),
          TextButton(onPressed: () => setState(() => _mode = _Mode.choose), child: const Text(FieldStrings.back)),
        ]);
      case _Mode.outside:
        return _wrap(FieldStrings.askBlock(title), null, [
          TextField(controller: _title, decoration: const InputDecoration(labelText: FieldStrings.outsideTitle, isDense: true, border: OutlineInputBorder())),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            for (final d in GoalDomain.values) ChoiceChip(label: Text(d.labelAr), selected: _domain == d, onSelected: (_) => setState(() => _domain = d)),
          ]),
          const SizedBox(height: 8),
          endPicker(),
          Wrap(spacing: 8, children: [
            FilledButton(
              onPressed: _busy
                  ? null
                  : () {
                      final typed = _title.text.trim();
                      if (typed.isEmpty) return;
                      final domain = _domain;
                      final choice = _endChoice;
                      final at = endAt();
                      final endMinute = choice == EndChoice.now ? nowMin : (choice == EndChoice.at ? (at ?? endMin) : endMin);
                      _run(() async {
                        await commit(BlockAnswerKind.outside, choice, at, title: typed, domain: domain);
                        _offerRoutine = endMinute > startMin ? _routineOf(typed, ctx.date, startMin, endMinute) : null;
                      });
                    },
              child: const Text(FieldStrings.save),
            ),
            TextButton(onPressed: () => setState(() => _mode = _Mode.choose), child: const Text(FieldStrings.back)),
          ]),
        ]);
      case _Mode.choose:
        return _wrap(FieldStrings.askBlock(title), null, [
          _chips([
            (FieldStrings.planned, () => setState(() => _mode = _Mode.endPlanned)),
            (FieldStrings.other, () => setState(() => _mode = _Mode.other)),
            (FieldStrings.outside, () => setState(() => _mode = _Mode.outside)),
          ]),
          _skipButton(q.ref),
        ]);
    }
  }

  Routine _routineOf(String title, DateTime date, int startMin, int endMin) {
    final dow = isoDow(date);
    return Routine.create(
      title: title,
      kind: BlockKind.other,
      dayOfWeek: dow,
      daysMask: 1 << (dow - 1),
      startTime: minuteLabel(startMin),
      endTime: minuteLabel(endMin),
    );
  }

  Widget _routineOffer() {
    final r = _offerRoutine;
    if (r == null) return const SizedBox.shrink();
    return _wrap(FieldStrings.addAsRoutine, null, [
      Wrap(spacing: 8, children: [
        FilledButton(
          onPressed: () {
            setState(() => _offerRoutine = null);
            showRoutineForm(context, initial: r);
          },
          child: const Text(FieldStrings.yes),
        ),
        TextButton(onPressed: () => setState(() => _offerRoutine = null), child: const Text(FieldStrings.no)),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final iso = toIsoDate(plan.date);
    final settings = ref.watch(effectiveSettingsProvider);
    final snap = ref.watch(fieldSnapshotProvider(iso)).valueOrNull;
    if (snap == null) return const SizedBox.shrink();
    final nowMin = minuteOfDay(snap.today, widget.now);

    // ---- tasks of this moment: shown with or without field mode; they move nothing and write nothing
    final ideas = ref.watch(scheduleIdeasProvider).valueOrNull ?? const <Idea>[];
    final moment = tasksForMoment(nowMin: nowMin, prayerEnd: snap.prayerEndMin, tasks: momentTasksOf(ideas, snap.today));
    final titles = {for (final i in ideas) i.id: i.title};

    // ---- the question
    final pending = pendingQuestions(fieldMode: settings.fieldMode, skipped: skippedRefs(settings), nowMin: nowMin, items: snap.items);
    FieldQuestion? question = pending.now.isEmpty ? null : pending.now.first;
    final picked = _picked;
    if (picked != null && snap.contexts.containsKey(picked) && pending.missed.any((m) => m.ref == picked)) question = FieldQuestion(kQuestionBlock, picked);
    if (question?.ref != _modeRef) {
      _modeRef = question?.ref;
      _mode = _Mode.choose;
      _endChoice = EndChoice.now;
    }

    final children = <Widget>[];
    if (moment.ids.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(FieldStrings.tasksOfMoment, style: Theme.of(context).textTheme.labelLarge),
          for (final id in moment.ids) Text('• ${titles[id] ?? ''}'),
          if (moment.more > 0) Text(FieldStrings.moreTasks(moment.more), style: Theme.of(context).textTheme.bodySmall),
        ]),
      ));
    }
    if (question != null) children.add(_question(question, snap, nowMin));
    if (_offerRoutine != null) children.add(_routineOffer());
    final others = [for (final m in pending.missed) if (m.ref != question?.ref) m];
    if (others.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(FieldStrings.missed, style: Theme.of(context).textTheme.labelLarge),
          for (final m in others)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(FieldStrings.missedEntry(snap.contexts[m.ref]?.title ?? '', minuteLabel(_item(snap, m.ref).endMin))),
              onTap: _busy ? null : () => setState(() => _picked = m.ref),
            ),
        ]),
      ));
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }
}
