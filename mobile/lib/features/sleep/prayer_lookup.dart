// OWNER: Member 5. Builds the synchronous prayer-time lookup that rule S needs (anchored sleep targets).
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import 'sleep_adherence.dart';

/// Fetches the prayer days in [from]..[to] (inclusive) — only when [needed] (some target is anchored) —
/// and returns a lookup over them. A day that cannot be fetched is simply unknown (rule S then falls back).
Future<PrayerTimeLookup> loadPrayerLookup({
  required bool needed,
  required DateTime from,
  required DateTime to,
  required Future<PrayerDay> Function(String iso) fetch,
}) async {
  if (!needed) return (iso, p) => null;
  final days = <PrayerDay>[];
  var d = DateTime(from.year, from.month, from.day);
  final last = DateTime(to.year, to.month, to.day);
  while (!d.isAfter(last)) {
    try {
      days.add(await fetch(toIsoDate(d)));
    } catch (_) {}
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return prayerLookupFromDays(days);
}
