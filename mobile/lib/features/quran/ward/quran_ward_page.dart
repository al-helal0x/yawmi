// OWNER: Member 4. /quran/today[?surah=N] — the recitation session (contracts/quran_reader.md §4, quran_ui.md §4).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/models/models.dart';
import '../../../shared/repo.dart';
import '../../../shared/theme.dart';
import 'quran_ward_logic.dart';
import 'quran_ward_providers.dart';
import 'quran_ward_strings.dart';
import 'recite_card.dart';
import 'recite_session.dart';

class QuranWardPage extends ConsumerStatefulWidget {
  const QuranWardPage({super.key, this.surah});

  /// Only the segments of this surah; null = today's ward.
  final int? surah;

  @override
  ConsumerState<QuranWardPage> createState() => _QuranWardPageState();
}

class _QuranWardPageState extends ConsumerState<QuranWardPage> with QuranTodayState {
  ReciteSession _session = ReciteSession();
  String? _sessionDay;
  bool _undoing = false;

  @override
  Widget build(BuildContext context) {
    if (_sessionDay != today) {
      _sessionDay = today;
      _session = ReciteSession();
    }
    final day = ref.watch(quranWardProvider(today));
    final surah = widget.surah;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(surah == null ? QuranWardStrings.title : QuranWardStrings.surahTitle(surah)),
          actions: [TextButton(onPressed: () => context.go('/quran'), child: const Text(QuranWardStrings.library))],
        ),
        body: day.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: Text(QuranWardStrings.loadError)),
          data: _body,
        ),
      ),
    );
  }

  Widget _body(WardDay? day) {
    if (day == null) return const _Invite(text: QuranWardStrings.offText, button: QuranWardStrings.goEnable);
    if (!day.hasSegments) return const _Invite(text: QuranWardStrings.addMemorised, button: QuranWardStrings.library);

    final surah = widget.surah;
    final items = surah == null
        ? dayItems(day)
        : surahItems(
            ref.watch(quranSegmentsProvider).valueOrNull ?? const <QuranSegmentRow>[],
            ref.watch(quranTestsProvider).valueOrNull ?? const <QuranTestRow>[],
            surah,
            today,
          );
    final queue = _session.queue(items);
    final done = items.length - queue.length;
    final current = queue.isEmpty ? null : queue.first;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (day.assess && surah == null)
          const Padding(padding: EdgeInsets.only(bottom: 8), child: Text(QuranWardStrings.assessNote)),
        if (items.isNotEmpty) ...[
          LinearProgressIndicator(value: done / items.length),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(QuranWardStrings.progress(done, items.length), style: theme.textTheme.bodySmall),
          ),
        ],
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(surah == null ? QuranWardStrings.nothingToday : QuranWardStrings.noSurahSegments),
          )
        else if (current == null) ...[
          const Icon(Icons.check_circle, color: kBrand, size: 40),
          const SizedBox(height: 8),
          const Text(QuranWardStrings.sessionDone, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => setState(_session.again), child: const Text(QuranWardStrings.reciteAgain)),
        ] else
          // the key starts every segment with the text hidden and nothing marked
          ReciteCard(
            key: ValueKey('${current.id}#${_session.round}'),
            segment: current.ward.segment,
            prompt: current.prompt,
            onRecord: ({int? errors, String? start, required bool other, required Set<int> ayat}) =>
                _record(current.ward.segment, errors: errors, start: start, other: other, ayat: ayat),
          ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          TextButton.icon(
            onPressed: _session.lastTestId == null || _undoing ? null : _undo,
            icon: const Icon(Icons.undo),
            label: const Text(QuranWardStrings.undo),
          ),
          if (current != null)
            TextButton.icon(
              onPressed: queue.length < 2 ? null : () => setState(() => _session.postpone(current.id)),
              icon: const Icon(Icons.schedule),
              label: const Text(QuranWardStrings.postpone),
            ),
        ]),
        if (surah == null) _NewStatus(allowed: day.newAllowed, reason: day.newPausedReason),
      ]),
    );
  }

  Future<void> _record(QuranSegmentRow segment, {int? errors, String? start, required bool other, required Set<int> ayat}) async {
    final messenger = ScaffoldMessenger.of(context);
    final session = _session;
    var ok = false;
    try {
      final row = buildTestRow(segment: segment, now: DateTime.now(), errors: errors, start: start, other: other, errorAyat: ayat);
      final saved = await repoOf<QuranTestRow>().upsert(row);
      session.recorded(segmentId: segment.id, testId: saved.id);
      ok = true;
    } catch (_) {
      ok = false;
    }
    messenger.showSnackBar(SnackBar(content: Text(ok ? QuranWardStrings.saved : QuranWardStrings.saveError)));
    if (mounted) setState(() {});
  }

  /// Soft delete of the last test recorded in this session.
  Future<void> _undo() async {
    final id = _session.lastTestId;
    if (id == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final session = _session;
    setState(() => _undoing = true);
    try {
      await repoOf<QuranTestRow>().softDelete(id);
      session.undone();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text(QuranWardStrings.saveError)));
    }
    if (mounted) setState(() => _undoing = false);
  }
}

/// Shown while the feature is off or nothing has been added yet.
class _Invite extends StatelessWidget {
  const _Invite({required this.text, required this.button});
  final String text;
  final String button;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.auto_stories_outlined, size: 40, color: kBrand),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: () => context.go('/quran'), child: Text(button)),
          ]),
        ),
      );
}

class _NewStatus extends StatelessWidget {
  const _NewStatus({required this.allowed, required this.reason});
  final bool allowed;
  final String? reason;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 12),
        child: ListTile(
          leading: const Icon(Icons.add_circle_outline),
          title: const Text(QuranWardStrings.newTitle),
          subtitle: Text(allowed ? QuranWardStrings.newAllowed : QuranWardStrings.newPaused(reason)),
        ),
      );
}
