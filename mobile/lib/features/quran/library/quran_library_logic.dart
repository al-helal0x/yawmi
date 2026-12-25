// OWNER: Member 5. Pure logic of "محفوظي" (contracts/quran_ui.md sections 2 and 3): settings merge, add preparation
// (split + skip what already exists) and grouping of the list. Numbers only: no Quran text. No Flutter imports.
import '../../../shared/models/models.dart';
import '../../../shared/quran_data.dart';
import '../ranges/ranges.dart';

int clampInt(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

const int kNearMinMax = 120;
const int kFarMinMax = 240;
const int kSecPerPageMin = 30;
const int kSecPerPageMax = 600;

/// Deep copy of the switch-on settings (the days' focus). The constant itself is never handed out.
Map<String, dynamic> quranEnableSettings() => _copyMap(kQuranEnableSettings);

Map<String, dynamic> _copyMap(Map<String, dynamic> m) => {
      for (final e in m.entries) e.key: _copyValue(e.value),
    };

Object? _copyValue(Object? v) {
  if (v is Map) return _copyMap(Map<String, dynamic>.from(v));
  if (v is List) return [for (final x in v) _copyValue(x)];
  return v;
}

/// The stored settings with the edited fields merged in. Every other key (focus and the rest) is kept as it is.
/// Values are clamped: near_min 0..120, far_min 0..240, sec_per_page 30..600, rest_dow = ISO days 1..7 (unique, sorted).
/// A field left null is not touched.
Map<String, dynamic> mergeQuranSettings(
  Map<String, dynamic>? current, {
  int? nearMin,
  int? farMin,
  int? secPerPage,
  List<int>? restDow,
}) {
  final out = _copyMap(current ?? const <String, dynamic>{});
  if (nearMin != null) out['near_min'] = clampInt(nearMin, 0, kNearMinMax);
  if (farMin != null) out['far_min'] = clampInt(farMin, 0, kFarMinMax);
  if (secPerPage != null) out['sec_per_page'] = clampInt(secPerPage, kSecPerPageMin, kSecPerPageMax);
  if (restDow != null) {
    final days = <int>{for (final d in restDow) if (d >= 1 && d <= 7) d}.toList()..sort();
    out['rest_dow'] = days;
  }
  return out;
}

/// Whole number from text typed with ASCII or Arabic-Indic digits, or null.
int? parseWholeNumber(String raw) {
  const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in raw.trim().split('')) {
    final a = arabicIndic.indexOf(ch);
    final p = persian.indexOf(ch);
    b.write(a >= 0 ? '$a' : (p >= 0 ? '$p' : ch));
  }
  return int.tryParse(b.toString());
}

enum AddStatus { ok, invalidRange, invalidRating }

/// What an "add" would do: the new rows and how many segments are skipped because they already exist.
class AddPlan {
  const AddPlan(this.status, this.toAdd, this.skipped);
  final AddStatus status;
  final List<QuranSegmentRow> toAdd;
  final int skipped;
}

bool _overlaps(QuranRangeSegment s, QuranSegmentRow e) =>
    e.deletedAt == null && e.surah == s.surah && e.page == s.page && s.ayahFrom <= e.ayahTo && e.ayahFrom <= s.ayahTo;

/// Prepares the rows of an add: [splitRange] gives the segments; a segment that overlaps a live one (same surah, same
/// page, shared ayahs) is skipped; rating is 0..10 and is stored x10 (`rating10`); `memorized_on` = [today].
/// A reversed or unknown range, or a rating outside 0..10, adds nothing.
AddPlan prepareAdd({
  required List<List<int>> rows,
  required List<QuranSegmentRow> existing,
  required int surahFrom,
  required int ayahFrom,
  required int surahTo,
  required int ayahTo,
  required int rating,
  required bool isNew,
  required String today,
}) {
  if (rating < 0 || rating > 10) return const AddPlan(AddStatus.invalidRating, [], 0);
  final segs = splitRange(rows, surahFrom, ayahFrom, surahTo, ayahTo);
  if (segs == null) return const AddPlan(AddStatus.invalidRange, [], 0);
  final toAdd = <QuranSegmentRow>[];
  var skipped = 0;
  for (final s in segs) {
    if (existing.any((e) => _overlaps(s, e))) {
      skipped++;
      continue;
    }
    toAdd.add(QuranSegmentRow.create(
      surah: s.surah,
      ayahFrom: s.ayahFrom,
      ayahTo: s.ayahTo,
      page: s.page,
      halves: s.halves,
      rating10: rating * 10,
      memorizedOn: today,
      isNew: isNew,
    ));
  }
  return AddPlan(AddStatus.ok, toAdd, skipped);
}

/// The segments of one surah in the list.
class SurahGroup {
  const SurahGroup(this.surah, this.name, this.segments);
  final int surah;
  final String name;
  final List<QuranSegmentRow> segments;
}

String surahName(int surah) => (surah >= 1 && surah <= kSurahNames.length) ? kSurahNames[surah - 1] : '$surah';

/// Live segments grouped by surah (in mushaf order); inside a surah by page then first ayah.
List<SurahGroup> groupBySurah(List<QuranSegmentRow> rows) {
  final by = <int, List<QuranSegmentRow>>{};
  for (final r in rows) {
    if (r.deletedAt != null) continue;
    by.putIfAbsent(r.surah, () => <QuranSegmentRow>[]).add(r);
  }
  final surahs = by.keys.toList()..sort();
  return [
    for (final s in surahs)
      SurahGroup(
        s,
        surahName(s),
        by[s]!
          ..sort((a, b) {
            final c = a.page.compareTo(b.page);
            return c != 0 ? c : a.ayahFrom.compareTo(b.ayahFrom);
          }),
      ),
  ];
}

/// rating10 (0..100) as a whole number out of 10, half up with integers: floor((2n+d)/(2d)).
int ratingOutOfTen(int rating10) => (2 * rating10 + 10) ~/ 20;

/// Number of ayahs of [surah] in the positions data (0 when unknown).
int ayahCountOf(List<List<int>> rows, int surah) {
  var n = 0;
  for (final r in rows) {
    if (r[0] == surah) n++;
  }
  return n;
}
