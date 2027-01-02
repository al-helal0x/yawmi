// OWNER: Member 4. The "حالة المزامنة" screen (contracts/phase4_field.md §9): the state in neutral words, the last success,
// what is waiting to be sent per table, the last 20 events, "جرّب الآن" and "نسخ التشخيص" (text the owner pastes to the manager).
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'settings_logic.dart' show syncReasonText;

import '../../app/env.dart';
import '../../core/sync/sync_engine.dart';
import 'sync_conflicts_section.dart';
import 'sync_status_logic.dart';
import 'sync_status_strings.dart';

class SyncStatusPage extends ConsumerStatefulWidget {
  const SyncStatusPage({super.key});

  @override
  ConsumerState<SyncStatusPage> createState() => _SyncStatusPageState();
}

class _SyncStatusPageState extends ConsumerState<SyncStatusPage> {
  int _refresh = 0; // bumped to read the unsent counts again

  Future<void> _tryNow() async {
    await syncNow();
    if (mounted) setState(() => _refresh++);
  }

  Future<void> _copy() async {
    final text = SyncEngine.instance.eventLog.diagnostics(appVersion: kAppVersionLabel, platform: Platform.operatingSystem, now: DateTime.now());
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(SyncStatusStrings.copied)));
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(syncStatusProvider).valueOrNull ?? SyncStatus.idle;
    final engine = SyncEngine.instance;
    final theme = Theme.of(context);
    final conflicts = ref.watch(syncConflictsProvider).valueOrNull?.length ?? 0;
    final last = engine.lastSyncedAt;
    final events = eventsNewestFirst(engine.eventLog.events);

    return Scaffold(
      appBar: AppBar(title: const Text(SyncStatusStrings.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (kIsDemo)
            const Text(SyncStatusStrings.demo)
          else ...[
            Text(syncStatusWord(status, needsSignIn: engine.needsSignIn, conflicts: conflicts), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Builder(builder: (_) {
              final reason = syncReasonText(engine.lastError);
              if (reason == null || status == SyncStatus.idle || status == SyncStatus.syncing) return const SizedBox.shrink();
              return Padding(padding: const EdgeInsets.only(top: 6), child: SelectableText(reason, textDirection: TextDirection.ltr, style: theme.textTheme.bodySmall));
            }),
            const SyncConflictsSection(),
            const SizedBox(height: 6),
            Text('${SyncStatusStrings.lastSuccess}: ${last == null ? SyncStatusStrings.never : clockOf(last)}'),
            const SizedBox(height: 16),
            Text(SyncStatusStrings.unsentTitle, style: theme.textTheme.titleSmall),
            FutureBuilder<Map<String, int>>(
              key: ValueKey('$_refresh-$status-${last?.millisecondsSinceEpoch}'),
              future: engine.unsentCounts(),
              builder: (context, snap) {
                final lines = unsentLines(snap.data ?? const <String, int>{});
                if (lines.isEmpty) return const Padding(padding: EdgeInsets.only(top: 4), child: Text(SyncStatusStrings.unsentNone));
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final l in lines) Text(l, textDirection: TextDirection.ltr)]);
              },
            ),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 4, children: [
              FilledButton(onPressed: status == SyncStatus.syncing ? null : _tryNow, child: const Text(SyncStatusStrings.tryNow)),
              OutlinedButton(onPressed: _copy, child: const Text(SyncStatusStrings.copy)),
            ]),
            const SizedBox(height: 4),
            Text(SyncStatusStrings.copyHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            Text(SyncStatusStrings.eventsTitle, style: theme.textTheme.titleSmall),
            if (events.isEmpty) const Padding(padding: EdgeInsets.only(top: 4), child: Text(SyncStatusStrings.noEvents)),
            for (final e in events) Padding(padding: const EdgeInsets.only(top: 4), child: Text(eventLine(e))),
          ],
        ],
      ),
    );
  }
}
