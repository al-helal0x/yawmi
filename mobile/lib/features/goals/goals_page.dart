// OWNER: Member 5. Goals with weekly progress and one-tap logging.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'activity_log_sheet.dart';
import 'goal_form.dart';
import 'goal_progress.dart';
import 'goals_providers.dart';
import 'goals_strings.dart';

const _quickMinutes = [15, 30, 60];

class GoalsPage extends ConsumerWidget {
  const GoalsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(goalProgressProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(GoalsStrings.title),
        actions: [
          IconButton(tooltip: GoalsStrings.add, icon: const Icon(Icons.add), onPressed: () => showGoalForm(context)),
        ],
      ),
      body: progress.when(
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
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final m in _quickMinutes)
                ActionChip(
                  label: Text(GoalsStrings.quickLabel(m)),
                  onPressed: () async {
                    await logActivity(g, m);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(const SnackBar(content: Text(GoalsStrings.logSaved), duration: Duration(seconds: 2)));
                    }
                  },
                ),
              ActionChip(
                avatar: const Icon(Icons.history, size: 18),
                label: const Text(GoalsStrings.logHistory),
                onPressed: () => showActivityLogSheet(context, g),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
