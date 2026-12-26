// OWNER: Member 5. Goals with weekly progress and one-tap logging.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/theme.dart';
import '../ideas/notebook_card.dart';
import '../ideas/open_new.dart';
import 'achievement_picker.dart';
import 'activity_log_sheet.dart';
import 'goal_form.dart';
import 'goal_progress.dart';
import 'goals_providers.dart';
import 'goals_strings.dart';
import 'pace.dart';
import 'pages_strings.dart';
import 'quick_log.dart';

class GoalsPage extends ConsumerStatefulWidget {
  const GoalsPage({super.key, this.openNew = false});

  /// From `?new=1`.
  final bool openNew;

  @override
  ConsumerState<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends ConsumerState<GoalsPage> with OpenNewOnce<GoalsPage> {
  /// Ids of the goals whose card is open (logging reorders the list, so this is kept here, not in the card).
  final Set<String> _openCards = {};

  @override
  bool get wantsNew => widget.openNew;
  @override
  String get cleanLocation => '/goals';

  @override
  Future<void> openNewForm() async {
    final goals = await ref.read(goalsProvider.future);
    if (!mounted) return;
    await showAchievementForm(context, goals);
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(goalProgressProvider);
    // no AppBar: the section has one title, above the tabs (contracts/visual_style.md)
    return Scaffold(
      body: SafeArea(
       child: progress.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.flag_outlined, size: 56, color: Theme.of(context).colorScheme.outline),
                    const SizedBox(height: 12),
                    Text(GoalsStrings.emptyTitle, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    const Text(GoalsStrings.emptyHint, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => showGoalForm(context),
                      icon: const Icon(Icons.add),
                      label: const Text(GoalsStrings.add),
                    ),
                  ]),
                ),
              )
            : Column(children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final id = list[i].goal.id;
                      return _GoalCard(
                        key: ValueKey(id),
                        p: list[i],
                        open: _openCards.contains(id),
                        onToggle: () => setState(() {
                          if (!_openCards.remove(id)) _openCards.add(id);
                        }),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                      onPressed: () => showGoalForm(context),
                      icon: const Icon(Icons.add),
                      label: const Text(GoalsStrings.add),
                    ),
                  ),
                ),
              ]),
       ),
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({super.key, required this.p, required this.open, required this.onToggle});
  final GoalProgress p;
  final bool open;
  final VoidCallback onToggle;

  /// The one line under the title: this week in the goal's own unit(s).
  String get _summary {
    if (p.completed) return GoalsStrings.completed;
    final what = [
      if (p.target > 0) GoalsStrings.weekMinutes(p.doneMin, p.target),
      if (p.targetPages > 0) GoalsStrings.weekPages(p.donePages, p.targetPages),
    ];
    return what.isEmpty ? GoalsStrings.noTarget : GoalsStrings.thisWeek(what.join(' · '));
  }

  Widget _bar(BuildContext context, double value) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 8,
        backgroundColor: theme.brightness == Brightness.light ? kTrack : theme.colorScheme.surfaceContainerHighest,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final g = p.goal;
    return Opacity(
      opacity: g.active ? 1 : 0.6,
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // closed: the two lines of the design; a tap shows progress, quick log, history and edit
          InkWell(
            onTap: onToggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 80),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 14, end: 10, top: 8, bottom: 8),
                child: Row(children: [
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(g.title, style: kCardTitleStyle),
                      const SizedBox(height: 2),
                      Text(_summary, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                    ]),
                  ),
                  Icon(open ? Icons.expand_less : Icons.expand_more, size: 20, color: cs.onSurfaceVariant),
                ]),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(g.domain.labelAr, style: TextStyle(color: cs.primary, fontSize: 12))),
                  IconButton(
                    tooltip: GoalsStrings.edit,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: () => showGoalForm(context, goal: g),
                  ),
                ]),
                const SizedBox(height: 6),
                if (!p.usesPages) ...[
                  // minutes goal: exactly as before
                  if (p.target > 0) ...[
                    _bar(context, p.fraction),
                    const SizedBox(height: 6),
                    Text(
                      p.completed ? GoalsStrings.completed : '${GoalsStrings.progress(p.doneMin, p.target)} · ${GoalsStrings.remaining(p.remaining)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ] else
                    Text(GoalsStrings.noTarget, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(GoalsStrings.todayTotal(p.todayMin), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.primary)),
                ] else ...[
                  if (p.target <= 0 && p.targetPages <= 0)
                    Text(GoalsStrings.noTarget, style: Theme.of(context).textTheme.bodySmall),
                  if (p.target > 0) ...[
                    _bar(context, p.minutesFraction),
                    const SizedBox(height: 4),
                    Text('${GoalsStrings.progress(p.doneMin, p.target)} · ${GoalsStrings.remaining(p.remaining)}', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 6),
                  ],
                  if (p.targetPages > 0) ...[
                    _bar(context, p.pagesFraction),
                    const SizedBox(height: 4),
                    Text('${PagesStrings.progressPages(p.donePages, p.targetPages)} · ${PagesStrings.remainingPages(p.remainingPages)}', style: Theme.of(context).textTheme.bodySmall),
                  ],
                  if (p.completed) Text(GoalsStrings.completed, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(
                    p.usesMinutes
                        ? '${GoalsStrings.todayTotal(p.todayMin)} · ${PagesStrings.pagesOf(p.todayPages)}'
                        : PagesStrings.todayPagesOnly(p.todayPages),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.primary),
                  ),
                ],
                const SizedBox(height: 8),
                _QuickLogRow(goal: g),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => showActivityLogSheet(context, g),
                    icon: const Icon(Icons.history, size: 18),
                    label: const Text(GoalsStrings.logHistory),
                  ),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// One tap on 5/10/15/20/30 min or a custom minutes field: creates a `done` activity starting now (goal's domain).
class _QuickLogRow extends StatefulWidget {
  const _QuickLogRow({required this.goal});
  final Goal goal;
  @override
  State<_QuickLogRow> createState() => _QuickLogRowState();
}

class _QuickLogRowState extends State<_QuickLogRow> {
  final _ctrl = TextEditingController();
  final _pages = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _log(int minutes) async {
    if (!isPagesInputValid(_pages.text)) {
      setState(() => _error = PagesStrings.pagesInvalid);
      return;
    }
    final pages = goalUsesPages(widget.goal) ? parseQuickPages(_pages.text) : null;
    await logActivity(widget.goal, minutes, pages: pages);
    if (pages != null) _pages.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(pages == null ? GoalsStrings.loggedMinutes(minutes) : '${GoalsStrings.loggedMinutes(minutes)} · ${PagesStrings.loggedPages(pages)}'),
        duration: const Duration(seconds: 2),
      ));
  }

  Future<void> _submitCustom() async {
    final m = parseQuickMinutes(_ctrl.text);
    if (m == null) {
      setState(() => _error = GoalsStrings.quickLogInvalid);
      return;
    }
    setState(() => _error = null);
    _ctrl.clear();
    FocusScope.of(context).unfocus();
    await _log(m);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (goalUsesPages(widget.goal)) ...[
        SizedBox(
          width: 200,
          child: TextField(
            controller: _pages,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              hintText: PagesStrings.logPagesHint,
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
            ),
          ),
        ),
        const SizedBox(height: 6),
      ],
      Wrap(spacing: 6, runSpacing: 4, children: [
        for (final m in kQuickLogPresets)
          ActionChip(label: Text(GoalsStrings.quickLabel(m)), onPressed: () => _log(m)),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        SizedBox(
          width: 140,
          child: TextField(
            controller: _ctrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: GoalsStrings.quickLogHint,
              isDense: true,
              errorText: _error,
              border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submitCustom(),
          ),
        ),
        const SizedBox(width: 6),
        FilledButton.tonal(onPressed: _submitCustom, child: const Text(GoalsStrings.quickLogDo)),
      ]),
    ]);
  }
}
