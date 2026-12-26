// OWNER: Member 5. Goals with weekly progress and one-tap logging.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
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
    return Scaffold(
      appBar: AppBar(
        title: const Text(GoalsStrings.title),
        actions: [
          IconButton(tooltip: GoalsStrings.add, icon: const Icon(Icons.add), onPressed: () => showGoalForm(context)),
        ],
      ),
      body: progress.when(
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
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _GoalCard(p: list[i]),
              ),
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.p});
  final GoalProgress p;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final g = p.goal;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Opacity(
        opacity: g.active ? 1 : 0.6,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(g.title, style: Theme.of(context).textTheme.titleMedium)),
              Text(g.domain.labelAr, style: TextStyle(color: cs.primary, fontSize: 12)),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () => showGoalForm(context, goal: g),
              ),
            ]),
            const SizedBox(height: 6),
            if (!p.usesPages) ...[
              // minutes goal: exactly as before
              if (p.target > 0) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: p.fraction, minHeight: 8),
                ),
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
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: p.minutesFraction, minHeight: 8),
                ),
                const SizedBox(height: 4),
                Text('${GoalsStrings.progress(p.doneMin, p.target)} · ${GoalsStrings.remaining(p.remaining)}', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 6),
              ],
              if (p.targetPages > 0) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: p.pagesFraction, minHeight: 8),
                ),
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
