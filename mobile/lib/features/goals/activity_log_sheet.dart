// OWNER: Member 5. Activity history for one goal + custom-duration logging.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'goals_providers.dart';
import 'goals_strings.dart';

Future<void> showActivityLogSheet(BuildContext context, Goal goal) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ActivityLogSheet(goal: goal),
  );
}

class _ActivityLogSheet extends ConsumerStatefulWidget {
  const _ActivityLogSheet({required this.goal});
  final Goal goal;
  @override
  ConsumerState<_ActivityLogSheet> createState() => _ActivityLogSheetState();
}

class _ActivityLogSheetState extends ConsumerState<_ActivityLogSheet> {
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Future<void> _addCustom() async {
    final m = int.tryParse(_custom.text.trim());
    if (m == null || m <= 0) return;
    await logActivity(widget.goal, m);
    _custom.clear();
  }

  String _fmt(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}-${two(l.month)}-${two(l.day)}  ${two(l.hour)}:${two(l.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final acts = ref.watch(activitiesProvider).valueOrNull ?? const <Activity>[];
    final mine = acts.where((a) => a.goalId == widget.goal.id).toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('${GoalsStrings.logTitle} — ${widget.goal.title}', style: Theme.of(context).textTheme.titleMedium),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _custom,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: GoalsStrings.logCustom,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                    ),
                    onSubmitted: (_) => _addCustom(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _addCustom, child: const Text(GoalsStrings.logAdd)),
              ]),
            ),
            Expanded(
              child: mine.isEmpty
                  ? const Center(child: Text(GoalsStrings.logEmpty))
                  : ListView.builder(
                      itemCount: mine.length,
                      itemBuilder: (_, i) {
                        final a = mine[i];
                        return ListTile(
                          title: Text('${a.durationMin} ${GoalsStrings.minutesShort}'),
                          subtitle: Text(_fmt(a.startedAt)),
                          trailing: IconButton(
                            tooltip: GoalsStrings.logDelete,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => repoOf<Activity>().softDelete(a.id),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
