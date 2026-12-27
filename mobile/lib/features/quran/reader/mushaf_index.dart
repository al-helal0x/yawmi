// OWNER: Member 5. The index of the mushaf (contracts/mushaf.md section 5, design/screens/quran/index.png):
// resume card, search, then surahs, juz and bookmarks.
import 'package:flutter/material.dart';
import '../../../shared/quran_data.dart';
import '../../../shared/quran_surah_meta.dart';
import '../../../shared/theme.dart';
import '../library/quran_library_logic.dart' show surahName;
import 'mushaf_logic.dart';
import 'mushaf_marks.dart';
import 'mushaf_page_view.dart';
import 'mushaf_pages.dart';
import 'quran_reader_prefs.dart';
import 'quran_reader_strings.dart';

enum _Tab { surahs, juz, marks }

class MushafIndex extends StatefulWidget {
  const MushafIndex({
    super.key,
    required this.mushaf,
    required this.theme,
    required this.saved,
    required this.marks,
    required this.onOpen,
    required this.onDelete,
    required this.onAbout,
    required this.onBack,
  });

  final Mushaf mushaf;
  final ReaderTheme theme;

  /// The last page read. null before the first reading: no resume card.
  final int? saved;

  /// Newest first. Empty also while they are being loaded.
  final List<Bookmark> marks;

  final ValueChanged<int> onOpen;
  final ValueChanged<Bookmark> onDelete;
  final VoidCallback onAbout;
  final VoidCallback onBack;

  @override
  State<MushafIndex> createState() => _MushafIndexState();
}

class _MushafIndexState extends State<MushafIndex> {
  final _field = TextEditingController();
  _Tab _tab = _Tab.surahs;

  MushafPalette get _palette => MushafPalette.of(widget.theme);
  bool get _night => widget.theme == ReaderTheme.night;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saved = widget.saved;
    final query = _field.text;
    return Scaffold(
      backgroundColor: _night ? _palette.paper : kCanvas,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              sliver: SliverList.list(
                children: [
                  _title(),
                  const SizedBox(height: 8),
                  if (saved != null) ...[_resume(saved), const SizedBox(height: 12)],
                  _searchField(),
                  const SizedBox(height: 12),
                  _tabs(),
                ],
              ),
            ),
            SliverPadding(
              // room under the last row for whatever floats over the screen
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: query.trim().isEmpty ? _tabList() : _results(query),
            ),
          ],
        ),
      ),
    );
  }

  Widget _title() {
    final p = _palette;
    return Row(
      children: [
        IconButton(
          tooltip: QuranReaderStrings.back,
          icon: const Icon(Icons.arrow_back),
          color: p.ink,
          onPressed: widget.onBack,
        ),
        Expanded(
          child: Text(
            QuranReaderStrings.title,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.ink),
          ),
        ),
        IconButton(
          tooltip: QuranReaderStrings.about,
          icon: const Icon(Icons.info_outline),
          color: p.ink,
          onPressed: widget.onAbout,
        ),
      ],
    );
  }

  Widget _resume(int number) {
    final names = widget.mushaf.page(number).groups.map((g) => surahName(g.surah)).join('، ');
    return Material(
      color: kBrand,
      borderRadius: BorderRadius.circular(kCardRadius),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(QuranReaderStrings.resume, style: TextStyle(fontSize: 12, color: Colors.white)),
            const SizedBox(height: 4),
            Text(
              '${QuranReaderStrings.surah(names)} · ${QuranReaderStrings.pageArabic(number)}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: kBrand,
                minimumSize: const Size(44, 44),
              ),
              onPressed: () => widget.onOpen(number),
              child: const Text(QuranReaderStrings.resumeButton),
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchField() {
    final p = _palette;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(kButtonRadius),
      borderSide: BorderSide(color: _night ? p.control : kLine),
    );
    return TextField(
      controller: _field,
      onChanged: (_) => setState(() {}),
      style: TextStyle(color: p.ink),
      decoration: InputDecoration(
        hintText: QuranReaderStrings.searchHint,
        hintStyle: TextStyle(color: p.muted),
        filled: true,
        fillColor: p.bar,
        border: border,
        enabledBorder: border,
      ),
    );
  }

  Widget _tabs() {
    final p = _palette;
    const names = <_Tab, String>{
      _Tab.surahs: QuranReaderStrings.surahsTab,
      _Tab.juz: QuranReaderStrings.juzTab,
      _Tab.marks: QuranReaderStrings.marksTab,
    };
    return Material(
      color: p.segment,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          children: [
            for (final entry in names.entries)
              Expanded(
                child: Semantics(
                  selected: entry.key == _tab,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      backgroundColor: entry.key == _tab ? p.bar : Colors.transparent,
                      foregroundColor: p.ink,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    // choosing a tab also ends the search
                    onPressed: () => setState(() {
                      _field.clear();
                      _tab = entry.key;
                    }),
                    child: Text(entry.value),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tabList() {
    switch (_tab) {
      case _Tab.surahs:
        return _list(114, (i) => _surahRow(i + 1));
      case _Tab.juz:
        return _list(widget.mushaf.juzStart.length, (i) {
          final start = widget.mushaf.juzStart[i + 1]!;
          return _row(
            title: Text(QuranReaderStrings.juzArabic(i + 1), style: TextStyle(color: _palette.ink)),
            detail: QuranReaderStrings.shortPage(start),
            onTap: () => widget.onOpen(start),
          );
        });
      case _Tab.marks:
        if (widget.marks.isEmpty) return _message(QuranReaderStrings.noMarks);
        return _list(widget.marks.length, (i) => _markRow(widget.marks[i]));
    }
  }

  Widget _results(String query) {
    final found = search(query, kSurahNames);
    final page = found.page;
    final rows = <Widget>[
      if (page != null)
        _row(
          title: Text(QuranReaderStrings.goToPageNumber(page), style: TextStyle(color: _palette.ink)),
          onTap: () => widget.onOpen(page),
        ),
      for (final surah in found.surahs) _surahRow(surah),
    ];
    if (rows.isEmpty) return _message(QuranReaderStrings.noResults);
    return _list(rows.length, (i) => rows[i]);
  }

  /// Rows on one card: only the first and last corners are rounded.
  Widget _list(int count, Widget Function(int index) row) {
    const corner = Radius.circular(kCardRadius);
    return SliverList.builder(
      itemCount: count,
      itemBuilder: (context, i) => Material(
        color: _palette.bar,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.vertical(
          top: i == 0 ? corner : Radius.zero,
          bottom: i == count - 1 ? corner : Radius.zero,
        ),
        child: row(i),
      ),
    );
  }

  Widget _message(String text) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: _palette.muted)),
      ),
    );
  }

  Widget _row({required Widget title, required VoidCallback onTap, Widget? leading, String? detail, Widget? trailing}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        margin: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _palette.track))),
        child: Row(
          children: [
            if (leading != null) ...[leading, const SizedBox(width: 12)],
            Expanded(child: title),
            if (detail != null) Text(detail, style: TextStyle(fontSize: 12, color: _palette.muted)),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }

  Widget _surahRow(int surah) {
    final p = _palette;
    final start = widget.mushaf.surahStart[surah]!;
    return _row(
      leading: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _night ? p.control : kBrandLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(arabicDigits(surah), style: TextStyle(fontSize: 13, color: p.frameInk)),
      ),
      title: Text(surahName(surah), style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 20, color: p.ink)),
      detail: '${QuranReaderStrings.ayahCount(kAyahCounts[surah - 1])} · ${QuranReaderStrings.shortPage(start)}',
      onTap: () => widget.onOpen(start),
    );
  }

  Widget _markRow(Bookmark mark) {
    final number = pageOfAyah(mark.surah, mark.ayah);
    return _row(
      title:
          Text(QuranReaderStrings.markTitle(surahName(mark.surah), mark.ayah), style: TextStyle(color: _palette.ink)),
      detail: QuranReaderStrings.shortPage(number),
      trailing: IconButton(
        tooltip: QuranReaderStrings.deleteMark,
        icon: const Icon(Icons.delete_outline),
        color: _palette.muted,
        onPressed: () => widget.onDelete(mark),
      ),
      onTap: () => widget.onOpen(number),
    );
  }
}
