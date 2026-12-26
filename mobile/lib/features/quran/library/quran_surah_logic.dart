// OWNER: Member 5. What the surah screen derives from the test log. Pure Dart, numbers only.
import '../../../shared/models/models.dart';

/// The latest live test of the segment (by local date, then time), or null.
QuranTestRow? latestTest(String segmentId, List<QuranTestRow> tests) {
  QuranTestRow? best;
  for (final t in tests) {
    if (t.deletedAt != null || t.segmentId != segmentId) continue;
    if (best == null) {
      best = t;
      continue;
    }
    final day = t.testedOn.compareTo(best.testedOn);
    if (day > 0 || (day == 0 && t.at.isAfter(best.at))) best = t;
  }
  return best;
}

/// An ayah marked in recitations, and in how many of them.
class StumbleAyah {
  const StumbleAyah(this.ayah, this.times);
  final int ayah;
  final int times;
}

/// Derived from `error_ayat` of the live tests of these segments (all of one surah), in ayah order.
List<StumbleAyah> stumbleAyat(Set<String> segmentIds, List<QuranTestRow> tests) {
  final times = <int, int>{};
  for (final t in tests) {
    if (t.deletedAt != null || !segmentIds.contains(t.segmentId)) continue;
    for (final a in t.errorAyat.toSet()) {
      times[a] = (times[a] ?? 0) + 1;
    }
  }
  final ayat = times.keys.toList()..sort();
  return [for (final a in ayat) StumbleAyah(a, times[a]!)];
}
