// OWNER: Member 4. The conflicts of "حالة المزامنة" (contracts/sync_v2.md §4): the record, the fields that differ with
// both values, the time of "الأحدث", and two buttons of equal weight. Nothing is chosen for the person.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sync/sync_engine.dart';
import 'sync_status_logic.dart';
import 'sync_status_strings.dart';

class SyncConflictsSection extends ConsumerStatefulWidget {
  const SyncConflictsSection({super.key});

  @override
  ConsumerState<SyncConflictsSection> createState() => _SyncConflictsSectionState();
}

class _SyncConflictsSectionState extends ConsumerState<SyncConflictsSection> {
  bool _busy = false; // one choice at a time: a second tap does nothing

  Future<void> _choose(SyncConflict conflict, String choice) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final done = await SyncEngine.instance.resolveConflict(conflict, choice);
      if (!done && mounted) {
        ref.invalidate(syncConflictsProvider);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(SyncStatusStrings.changedMeanwhile)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(syncConflictsProvider).valueOrNull ?? const <SyncConflict>[];
    if (list.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 16),
      Text(SyncStatusStrings.conflictsTitle(list.length), style: theme.textTheme.titleSmall),
      for (final c in list) _card(theme, c),
    ]);
  }

  Widget _card(ThemeData theme, SyncConflict c) {
    final at = c.theirs['updated_at'];
    final title = recordTitle(c.table, c.mine);
    return Card(
      key: ValueKey('${c.table}/${c.id}'),
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title.isEmpty ? recordKind(c.table) : '${recordKind(c.table)}: $title', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(SyncStatusStrings.conflictHint, style: theme.textTheme.bodySmall),
          if (at is String) Text('${SyncStatusStrings.theirsAt}: ${dateTimeOf(at)}', style: theme.textTheme.bodySmall),
          for (final d in differences(c.mine, c.theirs)) ...[
            const SizedBox(height: 8),
            Text(d.label, style: theme.textTheme.labelLarge),
            Text('${SyncStatusStrings.mine}: ${d.mine}'),
            Text('${SyncStatusStrings.theirs}: ${d.theirs}'),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: _busy ? null : () => _choose(c, kKeepMine), child: const Text(SyncStatusStrings.mine))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: _busy ? null : () => _choose(c, kKeepTheirs), child: const Text(SyncStatusStrings.theirs))),
          ]),
        ]),
      ),
    );
  }
}
