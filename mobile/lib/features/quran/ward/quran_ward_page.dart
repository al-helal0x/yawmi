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
    final value = day.valueOrNull;
    final items = value == null || !value.hasSegments ? const <ReciteItem>[] : _items(value);
    final queue = _session.queue(items);
    final theme = Theme.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          // screen 09: the title and, at the other end, how far the session is
          title: Row(children: [
            Expanded(
              child: Text(
                surah == null ? QuranWardStrings.title : QuranWardStrings.surahTitle(surah),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
            ),
            if (items.isNotEmpty)
              Text(
                QuranWardStrings.progress(items.length - queue.length, items.length),
                style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
              ),
          ]),
        ),
        body: day.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: Text(QuranWardStrings.loadError)),
          data: (d) => _body(d, items, queue),
        ),
      ),
    );
  }

  List<ReciteItem> _items(WardDay day) {
    final surah = widget.surah;
    return surah == null
        ? dayItems(day)
        : surahItems(
            ref.watch(quranSegmentsProvider).valueOrNull ?? const <QuranSegmentRow>[],
            ref.watch(quranTestsProvider).valueOrNull ?? const <QuranTestRow>[],
            surah,
            today,
          );
  }

  Widget _body(WardDay? day, List<ReciteItem> items, List<ReciteItem> queue) {
    if (day == null) return const _Invite(text: QuranWardStrings.offText, button: QuranWardStrings.goEnable);
    if (!day.hasSegments) return const _Invite(text: QuranWardStrings.addMemorised, button: QuranWardStrings.library);

    final surah = widget.surah;
    final done = items.length - queue.length;
    final current = queue.isEmpty ? null : queue.first;
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    final tests = ref.watch(quranTestsProvider).valueOrNull ?? const <QuranTestRow>[];
    final bottomStyle = OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      backgroundColor: light ? Colors.white : theme.colorScheme.surfaceContainer,
      foregroundColor: theme.colorScheme.onSurface,
      side: BorderSide(color: theme.colorScheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kButtonRadius)),
      textStyle: const TextStyle(fontSize: 15),
    );

    // screen 09: the segment scrolls, «تراجع» and «أجّل» stay at the bottom
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (items.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: done / items.length,
                  minHeight: 10,
                  color: theme.colorScheme.primary,
                  backgroundColor: light ? kTrack : theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (day.assess && surah == null)
              const Padding(padding: EdgeInsets.only(bottom: 8), child: Text(QuranWardStrings.assessNote)),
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
                lastLine: _lastRecited(tests, current.id),
                onRecord: ({int? errors, String? start, required bool other, required Set<int> ayat}) =>
                    _record(current.ward.segment, errors: errors, start: start, other: other, ayat: ayat),
              ),
            if (surah == null) _NewStatus(allowed: day.newAllowed, reason: day.newPausedReason),
            const SizedBox(height: 8),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(64, 44)),
              onPressed: () => context.go('/quran'),
              child: const Text(QuranWardStrings.library),
            ),
          ]),
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(children: [
            Expanded(
              child: OutlinedButton(
                style: bottomStyle,
                onPressed: _session.lastTestId == null || _undoing ? null : _undo,
                child: const Text(QuranWardStrings.undo),
              ),
            ),
            if (current != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: bottomStyle,
                  onPressed: queue.length < 2 ? null : () => setState(() => _session.postpone(current.id)),
                  child: const Text(QuranWardStrings.postpone),
                ),
              ),
            ],
          ]),
        ),
      ),
    ]);
  }

  /// Days since the newest live test of the segment, as a line of text.
  String? _lastRecited(List<QuranTestRow> tests, String segmentId) {
    String? last;
    for (final t in tests) {
      if (t.deletedAt != null || t.segmentId != segmentId) continue;
      if (last == null || t.testedOn.compareTo(last) > 0) last = t.testedOn;
    }
    if (last == null) return null;
    // both days as UTC midnights: a clock change cannot shorten a day
    final days = DateTime.parse('${today}T00:00:00Z').difference(DateTime.parse('${last}T00:00:00Z')).inDays;
    return QuranWardStrings.lastRecited(days);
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
    _snack(messenger, ok ? QuranWardStrings.saved : QuranWardStrings.saveError);
    if (mounted) setState(() {});
  }

  /// Floats above the two bottom buttons, so that «تراجع» stays reachable.
  void _snack(ScaffoldMessengerState messenger, String text) {
    messenger.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
      content: Text(text),
    ));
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
      _snack(messenger, QuranWardStrings.saveError);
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
