// OWNER: Member 5. Route /quran/surah/:n (contracts/quran_reader.md section 3): the segments of a surah with their
// strength and last recitation, the ayahs marked in recitations, and the links to the mushaf and to recitation.
// Numbers and surah names only: no Quran text here.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/models/models.dart';
import '../../../shared/quran_data.dart';
import '../../../shared/repo.dart';
import '../../settings/settings_providers.dart';
import '../reader/mushaf_pages.dart';
import '../ward/quran_ward_logic.dart' show kCouldNotContinue;
import '../ward/quran_ward_providers.dart' show QuranTodayState;
import 'quran_library_logic.dart';
import 'quran_library_providers.dart';
import 'quran_library_strings.dart';
import 'quran_strength.dart';
import 'quran_strength_ui.dart';
import 'quran_surah_logic.dart';

final Map<int, int> _surahStartPage = buildMushaf(kQuranRows).surahStart;

/// «الجزء 29», or the span of a surah that crosses juz boundaries.
String _juzOfSurah(int surah) {
  final juz = [for (final r in kQuranRows) if (r[0] == surah) r[3]];
  return QuranLibraryStrings.juzSpan(juz.first, juz.last);
}

class QuranSurahPage extends ConsumerStatefulWidget {
  const QuranSurahPage({super.key, required this.surah});

  /// Null when the address does not name a surah.
  final int? surah;

  @override
  ConsumerState<QuranSurahPage> createState() => _QuranSurahPageState();
}

class _QuranSurahPageState extends ConsumerState<QuranSurahPage> with QuranTodayState {
  @override
  Widget build(BuildContext context) {
    final surah = widget.surah;
    if (surah == null || surah < 1 || surah > 114) {
      return Scaffold(
        appBar: AppBar(title: const Text(QuranLibraryStrings.title)),
        body: const Center(child: Text(QuranLibraryStrings.noSuchSurah)),
      );
    }
    final quran = ref.watch(userSettingsProvider).valueOrNull?.quran;
    final segments = ref.watch(quranSegmentsProvider);
    final tests = ref.watch(quranLibraryTestsProvider);
    final rows = segments.valueOrNull;
    final history = tests.valueOrNull;

    final mine = rows == null || history == null
        ? <SegmentStrength>[]
        : (segmentStrengths(rows, history, today, quran).where((s) => s.segment.surah == surah).toList()
          ..sort((a, b) {
            final c = a.segment.page.compareTo(b.segment.page);
            return c != 0 ? c : a.segment.ayahFrom.compareTo(b.segment.ayahFrom);
          }));
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    final openMushaf = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      icon: const Icon(Icons.auto_stories_outlined),
      label: const Text(QuranLibraryStrings.openInMushaf),
      onPressed: () => context.push('/quran/read?page=${_surahStartPage[surah]}'),
    );

    // the header of design 10 is part of the page; the recitation button stays at the bottom
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              children: [
                Row(children: [
                  if (Navigator.of(context).canPop()) const BackButton(),
                  Expanded(
                    child: Text(
                      QuranLibraryStrings.surahTitle(surahName(surah)),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(_juzOfSurah(surah), style: TextStyle(fontSize: 13, color: muted)),
                ]),
                const SizedBox(height: 12),
                if (rows == null || history == null) ...[
                  if (segments.hasError || tests.hasError)
                    const Text(QuranLibraryStrings.unreadable)
                  else
                    const Center(child: CircularProgressIndicator()),
                  const SizedBox(height: 12),
                  openMushaf,
                ] else ...[
                  ..._content(mine, history, muted),
                  openMushaf,
                ],
              ],
            ),
          ),
          if (quran != null && mine.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                onPressed: () => context.push('/quran/today?surah=$surah'),
                child: const Text(QuranLibraryStrings.reciteSurah),
              ),
            ),
        ]),
      ),
    );
  }

  List<Widget> _content(List<SegmentStrength> mine, List<QuranTestRow> history, Color muted) {
    final overall = mine.isEmpty ? null : surahStrengths(mine).single.strength;
    final stumbles = stumbleAyat({for (final s in mine) s.segment.id}, history);

    return [
      Semantics(
        label: mine.isEmpty ? strengthName(overall) : '${strengthName(overall)} · ${QuranLibraryStrings.segmentsOfSurah(mine.length)}',
        child: StrengthBar(mine),
      ),
      const SizedBox(height: 12),
      if (mine.isEmpty) ...[
        const Text(QuranLibraryStrings.empty),
        const SizedBox(height: 12),
      ],
      for (final s in mine) _segmentCard(s, latestTest(s.segment.id, history), muted),
      if (mine.isNotEmpty)
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text(QuranLibraryStrings.stumblesTitle, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              if (stumbles.isEmpty)
                const Text(QuranLibraryStrings.noStumbles)
              else
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final a in stumbles) Chip(label: Text(QuranLibraryStrings.stumble(a.ayah, a.times))),
                ]),
            ]),
          ),
        ),
    ];
  }

  Widget _segmentCard(SegmentStrength s, QuranTestRow? last, Color muted) {
    final row = s.segment;
    final details = [
      QuranLibraryStrings.pageNo(row.page),
      row.halves == 1 ? QuranLibraryStrings.halfPage : QuranLibraryStrings.fullPage,
      QuranLibraryStrings.rating('${ratingOutOfTen(row.rating10)}/10'),
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/quran/read?page=${row.page}'),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 16, end: 6, top: 12, bottom: 12),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(width: 10, decoration: BoxDecoration(color: strengthColor(s.strength), borderRadius: BorderRadius.circular(5))),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(QuranLibraryStrings.ayat(row.ayahFrom, row.ayahTo), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(_lastLine(last), style: TextStyle(fontSize: 13, color: muted)),
                  Text(details, style: TextStyle(fontSize: 12, color: muted)),
                ]),
              ),
              const SizedBox(width: 8),
              Center(child: Text(strengthName(s.strength), style: TextStyle(fontSize: 12, color: muted))),
              Center(
                child: IconButton(
                  tooltip: QuranLibraryStrings.delete,
                  icon: Icon(Icons.delete_outline, size: 20, color: muted),
                  onPressed: () => _delete(row),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  String _lastLine(QuranTestRow? last) {
    if (last == null) return QuranLibraryStrings.neverRecited;
    final errors = last.errors;
    final ayat = [...last.errorAyat.toSet()]..sort();
    final results = [
      if (errors == kCouldNotContinue) QuranLibraryStrings.couldNotContinue,
      if (ayat.isNotEmpty)
        QuranLibraryStrings.stumbledAt(ayat)
      else if (errors != null && errors != kCouldNotContinue)
        QuranLibraryStrings.errorCount(errors),
    ];
    return QuranLibraryStrings.lastRecitation(_ago(last.testedOn), results.isEmpty ? null : results.join(' · '));
  }

  /// Whole days between two local dates 'YYYY-MM-DD' (counted in UTC, so no clock change shifts them). A date after
  /// today is shown as it is.
  String _ago(String testedOn) {
    final a = DateTime.tryParse('${testedOn}T00:00:00Z');
    final b = DateTime.tryParse('${today}T00:00:00Z');
    if (a == null || b == null || a.isAfter(b)) return testedOn;
    return QuranLibraryStrings.daysAgo(b.difference(a).inDays);
  }

  Future<void> _delete(QuranSegmentRow s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(QuranLibraryStrings.deleteTitle),
        content: const Text(QuranLibraryStrings.deleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(QuranLibraryStrings.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(QuranLibraryStrings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await repoOf<QuranSegmentRow>().softDelete(s.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(QuranLibraryStrings.deleted), duration: Duration(seconds: 2)));
  }
}
