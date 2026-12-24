// OWNER: Member 5. Positions and segment ranges of the mushaf (contracts/quran_memory.md section 7, reference
// tools/quran_reference.py, vector quran_ranges.json). Numbers only (surah, ayah, page, juz, hizb, rub): no Quran text.
// Pure Dart. The data rows come from contracts/quran_positions.json and are PASSED IN (this file reads nothing).

/// One row of the positions data: [surah, ayah, page, juz, hizb, rub].
typedef QuranRow = List<int>;

const int kRowSurah = 0;
const int kRowAyah = 1;
const int kRowPage = 2;
const int kRowJuz = 3;
const int kRowHizb = 4;
const int kRowRub = 5;

/// Where an ayah sits in the mushaf.
class QuranPosition {
  const QuranPosition({required this.page, required this.juz, required this.hizb, required this.rub});
  final int page;
  final int juz;
  final int hizb;
  final int rub;

  @override
  bool operator ==(Object other) =>
      other is QuranPosition && other.page == page && other.juz == juz && other.hizb == hizb && other.rub == rub;

  @override
  int get hashCode => Object.hash(page, juz, hizb, rub);

  @override
  String toString() => 'QuranPosition(page: $page, juz: $juz, hizb: $hizb, rub: $rub)';
}

/// One segment: inside ONE page and ONE surah. `halves` is 1 for half a page (or less), else 2.
class QuranRangeSegment {
  const QuranRangeSegment({required this.surah, required this.page, required this.ayahFrom, required this.ayahTo, required this.halves});
  final int surah;
  final int page;
  final int ayahFrom;
  final int ayahTo;
  final int halves;

  @override
  bool operator ==(Object other) =>
      other is QuranRangeSegment &&
      other.surah == surah &&
      other.page == page &&
      other.ayahFrom == ayahFrom &&
      other.ayahTo == ayahTo &&
      other.halves == halves;

  @override
  int get hashCode => Object.hash(surah, page, ayahFrom, ayahTo, halves);

  @override
  String toString() => 'QuranRangeSegment($surah, page $page, $ayahFrom-$ayahTo, halves $halves)';
}

/// Page, juz, hizb and rub of (surah, ayah), or null when that ayah does not exist.
QuranPosition? positionOf(List<QuranRow> rows, int surah, int ayah) {
  for (final r in rows) {
    if (r[kRowSurah] == surah && r[kRowAyah] == ayah) {
      return QuranPosition(page: r[kRowPage], juz: r[kRowJuz], hizb: r[kRowHizb], rub: r[kRowRub]);
    }
  }
  return null;
}

/// True when (surahA, ayahA) comes after (surahB, ayahB).
bool _after(int surahA, int ayahA, int surahB, int ayahB) => surahA > surahB || (surahA == surahB && ayahA > ayahB);

/// One segment per (page, surah) for the range from (surahFrom, ayahFrom) to (surahTo, ayahTo) inclusive.
/// `halves` = 1 when the segment's ayahs are half of the page's ayahs or fewer, else 2.
/// Null for an unknown ayah or a reversed range.
List<QuranRangeSegment>? splitRange(List<QuranRow> rows, int surahFrom, int ayahFrom, int surahTo, int ayahTo) {
  if (positionOf(rows, surahFrom, ayahFrom) == null || positionOf(rows, surahTo, ayahTo) == null) return null;
  if (_after(surahFrom, ayahFrom, surahTo, ayahTo)) return null;

  final totalOnPage = <int, int>{};
  for (final r in rows) {
    final p = r[kRowPage];
    totalOnPage[p] = (totalOnPage[p] ?? 0) + 1;
  }

  // collect (surah, page, from, to) groups in order
  final surahs = <int>[];
  final pages = <int>[];
  final froms = <int>[];
  final tos = <int>[];
  for (final r in rows) {
    final s = r[kRowSurah];
    final a = r[kRowAyah];
    if (_after(surahFrom, ayahFrom, s, a)) continue; // before the start
    if (_after(s, a, surahTo, ayahTo)) continue; // after the end
    final page = r[kRowPage];
    final last = surahs.length - 1;
    if (last >= 0 && pages[last] == page && surahs[last] == s) {
      tos[last] = a;
    } else {
      surahs.add(s);
      pages.add(page);
      froms.add(a);
      tos.add(a);
    }
  }

  final out = <QuranRangeSegment>[];
  for (var i = 0; i < surahs.length; i++) {
    final count = tos[i] - froms[i] + 1;
    final total = totalOnPage[pages[i]] ?? 0;
    out.add(QuranRangeSegment(
      surah: surahs[i],
      page: pages[i],
      ayahFrom: froms[i],
      ayahTo: tos[i],
      halves: count * 2 <= total ? 1 : 2,
    ));
  }
  return out;
}
