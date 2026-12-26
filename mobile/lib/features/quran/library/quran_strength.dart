// OWNER: Member 5. Strength categories of "محفوظي" (contracts/quran_reader.md section 3). Pure Dart, integers only.
// The estimate comes from the engine's segmentState(...).r (permille); the engine is not changed. Numbers only.
import '../../../shared/models/models.dart';
import '../../../shared/quran_data.dart';
import '../engine/quran_engine.dart';
import '../ward/quran_ward_logic.dart' show engineSegments, engineTests;

/// Ordered from the weakest: a lower index needs more care.
enum QuranStrength { weak, soon, solid }

/// Percentages of the largest value of r (1000).
const int kSolidFrom = 900;
const int kSoonFrom = 700;

QuranStrength strengthOf(int r, {required bool failing}) {
  if (failing || r < kSoonFrom) return QuranStrength.weak;
  return r < kSolidFrom ? QuranStrength.soon : QuranStrength.solid;
}

QuranStrength _weaker(QuranStrength a, QuranStrength b) => a.index <= b.index ? a : b;

/// One live segment with its strength today.
class SegmentStrength {
  const SegmentStrength(this.segment, this.r, this.strength);
  final QuranSegmentRow segment;
  final int r;
  final QuranStrength strength;
}

/// The live segments only; [today] is 'YYYY-MM-DD'; [settings] is `user_settings.quran`.
List<SegmentStrength> segmentStrengths(
  List<QuranSegmentRow> segments,
  List<QuranTestRow> tests,
  String today,
  Map<String, dynamic>? settings,
) {
  final cfg = QuranSettings.fromJson(settings);
  final history = engineTests(tests);
  final rows = {for (final s in segments) s.id: s};
  final out = <SegmentStrength>[];
  for (final g in engineSegments(segments)) {
    final state = segmentState(g, history, today, cfg);
    out.add(SegmentStrength(rows[g.id]!, state.r, strengthOf(state.r, failing: state.failing)));
  }
  return out;
}

class SurahStrength {
  const SurahStrength(this.surah, this.strength, this.minR, this.count);
  final int surah;
  final QuranStrength strength;
  final int minR;
  final int count;
}

/// Surahs that hold segments, the neediest first: weakest category, then lowest r, then mushaf order.
/// A surah is as strong as its weakest segment.
List<SurahStrength> surahStrengths(List<SegmentStrength> segments) {
  final by = <int, List<SegmentStrength>>{};
  for (final s in segments) {
    by.putIfAbsent(s.segment.surah, () => <SegmentStrength>[]).add(s);
  }
  final out = <SurahStrength>[
    for (final e in by.entries)
      SurahStrength(
        e.key,
        e.value.map((s) => s.strength).reduce(_weaker),
        e.value.map((s) => s.r).reduce((a, b) => a < b ? a : b),
        e.value.length,
      ),
  ];
  out.sort((a, b) {
    var c = a.strength.index.compareTo(b.strength.index);
    if (c != 0) return c;
    c = a.minR.compareTo(b.minR);
    return c != 0 ? c : a.surah.compareTo(b.surah);
  });
  return out;
}

/// surah * 1000 + ayah -> juz.
final Map<int, int> _juzOfAyah = {for (final r in kQuranRows) r[0] * 1000 + r[1]: r[3]};

/// Juz number -> weakest category of the segments that touch it. A juz without segments has no entry.
/// A segment that crosses a juz boundary counts in both.
Map<int, QuranStrength> juzStrengths(List<SegmentStrength> segments) {
  final out = <int, QuranStrength>{};
  for (final s in segments) {
    final row = s.segment;
    final from = _juzOfAyah[row.surah * 1000 + row.ayahFrom];
    final to = _juzOfAyah[row.surah * 1000 + row.ayahTo];
    if (from == null || to == null) continue;
    for (var j = from; j <= to; j++) {
      final old = out[j];
      out[j] = old == null ? s.strength : _weaker(old, s.strength);
    }
  }
  return out;
}
