// OWNER: Member 5. Daily journal list (one entry per day).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/time_utils.dart';
import '../ideas/open_new.dart';
import 'journal_audio.dart';
import 'journal_editor.dart';
import 'journal_providers.dart';
import 'journal_strings.dart';

class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({super.key, this.openNew = false});

  /// From `?new=1`.
  final bool openNew;
  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> with OpenNewOnce<JournalPage> {
  @override
  bool get wantsNew => widget.openNew;
  @override
  String get cleanLocation => '/journal';

  /// Today's editor. One entry per day: an entry of today is opened, not doubled.
  @override
  Future<void> openNewForm() async {
    final all = await ref.read(journalProvider.future);
    if (!mounted) return;
    final iso = todayIso();
    await showJournalEditor(context, entry: entryForDate(all, iso), date: iso);
  }

  @override
  void initState() {
    super.initState();
    retryPendingAudioUploads();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (d == null || !mounted) return;
    final iso = toIsoDate(d);
    final existing = entryForDate(ref.read(journalProvider).valueOrNull ?? const [], iso);
    await showJournalEditor(context, entry: existing, date: iso);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(journalProvider);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(JournalStrings.title),
        actions: [
          IconButton(tooltip: JournalStrings.pickDate, icon: const Icon(Icons.calendar_month_outlined), onPressed: _pickDate),
        ],
      ),
      body: async.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (all) {
          final entries = sortedEntries(all);
          final today = entryForDate(entries, todayIso());
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            children: [
              if (today == null)
                Card(
                  margin: EdgeInsets.zero,
                  color: cs.primaryContainer,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  child: ListTile(
                    leading: Icon(Icons.edit_note, color: cs.onPrimaryContainer),
                    title: Text(JournalStrings.writeToday, style: TextStyle(color: cs.onPrimaryContainer)),
                    onTap: () => showJournalEditor(context, date: todayIso()),
                  ),
                ),
              if (entries.isEmpty) ...[
                const SizedBox(height: 48),
                Icon(Icons.book_outlined, size: 56, color: cs.outline),
                const SizedBox(height: 12),
                Text(JournalStrings.emptyTitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                const Text(JournalStrings.emptyHint, textAlign: TextAlign.center),
              ],
              for (final e in entries)
                Card(
                  margin: const EdgeInsets.only(top: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  child: ListTile(
                    onTap: () => showJournalEditor(context, entry: e),
                    leading: Text(
                      e.mood == null ? '📝' : JournalStrings.moods[(e.mood! - 1).clamp(0, 4)],
                      style: const TextStyle(fontSize: 26),
                    ),
                    title: Text(JournalStrings.dateLabel(e.entryDate)),
                    subtitle: e.body.isEmpty ? null : Text(e.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: e.audioPath == null ? null : const Icon(Icons.mic, size: 18),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
