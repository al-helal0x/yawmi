// OWNER: Member 4. What the short view of today shows (contracts/navigation_ui.md §3). Pure Dart.
import '../quran/ward/quran_ward_logic.dart';

/// "بقية اليوم": the item running at [now] and the three after it; between items, the next three.
/// [sorted] is ordered by start.
List<T> restOfDay<T>(List<T> sorted, DateTime now, {required DateTime Function(T) startOf, required DateTime Function(T) endOf}) {
  final ahead = [for (final i in sorted) if (endOf(i).isAfter(now)) i];
  final hasCurrent = ahead.any((i) => !startOf(i).isAfter(now));
  return ahead.take(hasCurrent ? 4 : 3).toList();
}

/// The ward is in "يحتاجك اليوم" only while something in today's list is not done yet.
bool wardNeedsYou(WardDay? day) {
  if (day == null || !day.hasSegments) return false;
  return [...day.near, ...day.block, ...day.prompts].any((i) => !i.done);
}
