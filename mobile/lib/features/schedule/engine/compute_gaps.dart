// OWNER: Member 4. Implements contracts/algorithms.md §2 (computeGaps). Pure Dart (no Flutter imports).
import '../../../shared/engine_types.dart';
import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import '../../../shared/time_utils.dart';

/// Free gaps inside [dayStart, dayEnd].
///
/// Every block (including `sleep` and `commute`) occupies time: sleep is never a free gap and
/// commutes are surfaced separately through [investableCommutes]. Overlapping blocks are merged
/// first. `usableMinutes = floor(minutes * (100 - safetyMarginPct) / 100)`; gaps shorter than
/// [minGapMin] (raw minutes) are dropped.
List<Gap> computeGaps(List<ResolvedBlock> blocks, DateTime dayStart, DateTime dayEnd, int safetyMarginPct,
    {int minGapMin = 15}) {
  if (!dayEnd.isAfter(dayStart)) return const [];

  // Clip to the window, drop empties, sort, merge.
  final spans = <(DateTime, DateTime)>[];
  for (final b in blocks) {
    final s = b.start.isBefore(dayStart) ? dayStart : b.start;
    final e = b.end.isAfter(dayEnd) ? dayEnd : b.end;
    if (e.isAfter(s)) spans.add((s, e));
  }
  spans.sort((a, b) => a.$1.compareTo(b.$1));
  final merged = <(DateTime, DateTime)>[];
  for (final sp in spans) {
    if (merged.isNotEmpty && !sp.$1.isAfter(merged.last.$2)) {
      if (sp.$2.isAfter(merged.last.$2)) merged[merged.length - 1] = (merged.last.$1, sp.$2);
    } else {
      merged.add(sp);
    }
  }

  final gaps = <Gap>[];
  var cursor = dayStart;
  void addGap(DateTime s, DateTime e) {
    final minutes = e.difference(s).inMinutes;
    if (minutes < minGapMin) return;
    final pct = safetyMarginPct.clamp(0, 100);
    gaps.add(Gap(start: s, end: e, minutes: minutes, usableMinutes: (minutes * (100 - pct)) ~/ 100));
  }

  for (final sp in merged) {
    if (sp.$1.isAfter(cursor)) addGap(cursor, sp.$1);
    if (sp.$2.isAfter(cursor)) cursor = sp.$2;
  }
  if (dayEnd.isAfter(cursor)) addGap(cursor, dayEnd);
  return gaps;
}

/// Day window per the contract: from Fajr to Isha + `bedtimeAfterIshaMin`.
({DateTime start, DateTime end}) dayBounds(DateTime date, PrayerDay prayer, UserSettings settings) {
  final iso = toIsoDate(date);
  return (
    start: hhmmOn(iso, prayer.fajr),
    end: hhmmOn(iso, prayer.isha).add(Duration(minutes: settings.bedtimeAfterIshaMin)),
  );
}

/// Commute blocks that can be invested (shown with a suggestion but not counted as free gaps).
List<ResolvedBlock> investableCommutes(List<ResolvedBlock> blocks, {int minMin = 15}) => [
      for (final b in blocks)
        if (b.kind == BlockKind.commute && b.end.difference(b.start).inMinutes >= minMin) b,
    ];

/// Total usable free minutes.
int totalUsableMinutes(List<Gap> gaps) => gaps.fold(0, (s, g) => s + g.usableMinutes);
