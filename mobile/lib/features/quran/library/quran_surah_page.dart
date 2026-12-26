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
    return Scaffold(
      appBar: AppBar(title: Text(QuranLibraryStrings.surahTitle(surahName(surah)))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: _content(surah),
      ),
    );
  }

  List<Widget> _content(int surah) {
    final quran = ref.watch(userSettingsProvider).valueOrNull?.quran;
    final segments = ref.watch(quranSegmentsProvider);
    final tests = ref.watch(quranLibraryTestsProvider);
    final rows = segments.valueOrNull;
    final history = tests.valueOrNull;

    final openMushaf = OutlinedButton.icon(
      icon: const Icon(Icons.auto_stories_outlined),
      label: const Text(QuranLibraryStrings.openInMushaf),
      onPressed: () => context.push('/quran/read?page=${_surahStartPage[surah]}'),
    );

    if (rows == null || history == null) {
      return [
        if (segments.hasError || tests.hasError)
          const Text(QuranLibraryStrings.unreadable)
        else
          const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 12),
        openMushaf,
      ];
    }

    final mine = segmentStrengths(rows, history, today, quran).where((s) => s.segment.surah == surah).toList()
      ..sort((a, b) {
        final c = a.segment.page.compareTo(b.segment.page);
        return c != 0 ? c : a.segment.ayahFrom.compareTo(b.segment.ayahFrom);
      });
    final overall = mine.isEmpty ? null : surahStrengths(mine).single.strength;
    final stumbles = stumbleAyat({for (final s in mine) s.segment.id}, history);

    return [
      Card(
        child: ListTile(
          leading: Icon(Icons.circle, color: strengthColor(overall)),
          title: Text(strengthName(overall)),
          subtitle: mine.isEmpty ? null : Text(QuranLibraryStrings.segmentsOfSurah(mine.length)),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (quran != null && mine.isNotEmpty)
          FilledButton.icon(
            icon: const Icon(Icons.record_voice_over_outlined),
            label: const Text(QuranLibraryStrings.reciteSurah),
            onPressed: () => context.push('/quran/today?surah=$surah'),
          ),
        openMushaf,
      ]),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(QuranLibraryStrings.listTitle, style: Theme.of(context).textTheme.titleMedium),
            if (mine.isEmpty) const Text(QuranLibraryStrings.empty),
            for (final s in mine) _segmentTile(s, latestTest(s.segment.id, history)),
          ]),
        ),
      ),
      if (mine.isNotEmpty) ...[
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(QuranLibraryStrings.stumblesTitle, style: Theme.of(context).textTheme.titleMedium),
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
      ],
    ];
  }

  Widget _segmentTile(SegmentStrength s, QuranTestRow? last) {
    final row = s.segment;
    final details = [
      QuranLibraryStrings.pageNo(row.page),
      row.halves == 1 ? QuranLibraryStrings.halfPage : QuranLibraryStrings.fullPage,
      QuranLibraryStrings.rating('${ratingOutOfTen(row.rating10)}/10'),
    ].join(' · ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.circle, size: 14, color: strengthColor(s.strength)),
      title: Text('${QuranLibraryStrings.ayat(row.ayahFrom, row.ayahTo)} · ${strengthName(s.strength)}'),
      subtitle: Text('$details\n${_lastLine(last)}'),
      isThreeLine: true,
      onTap: () => context.push('/quran/read?page=${row.page}'),
      trailing: IconButton(
        tooltip: QuranLibraryStrings.delete,
        icon: const Icon(Icons.delete_outline),
        onPressed: () => _delete(row),
      ),
    );
  }

  String _lastLine(QuranTestRow? last) {
    if (last == null) return QuranLibraryStrings.neverRecited;
    final errors = last.errors;
    final result = errors == null
        ? null
        : (errors == kCouldNotContinue ? QuranLibraryStrings.couldNotContinue : QuranLibraryStrings.errorCount(errors));
    return QuranLibraryStrings.lastRecitation(last.testedOn, result);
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
