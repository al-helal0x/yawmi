// OWNER: Member 5. Builds the synchronous prayer-time lookup that rule S needs (anchored sleep targets).
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import 'sleep_adherence.dart';

/// Longest wait for ONE prayer day. The days are fetched together, so the whole lookup is bounded by this too.
const Duration kPrayerLookupDayTimeout = Duration(seconds: 20);

Future<PrayerDay?> _fetchOrNull(Future<PrayerDay> Function(String iso) fetch, String iso, Duration timeout) async {
  try {
    return await fetch(iso).timeout(timeout);
  } catch (_) {
    return null;
  }
}

/// Fetches the prayer days in [from]..[to] (inclusive) — only when [needed] (some target is anchored) —
/// and returns a lookup over them. A day that cannot be fetched (error or longer than [dayTimeout]) is simply
/// unknown (rule S then falls back). The days are requested together, not one after the other, so a slow
/// network cannot add up to minutes of waiting.
Future<PrayerTimeLookup> loadPrayerLookup({
  required bool needed,
  required DateTime from,
  required DateTime to,
  required Future<PrayerDay> Function(String iso) fetch,
  Duration dayTimeout = kPrayerLookupDayTimeout,
}) async {
  if (!needed) return (iso, p) => null;
  final isos = <String>[];
  var d = DateTime(from.year, from.month, from.day);
  final last = DateTime(to.year, to.month, to.day);
  while (!d.isAfter(last)) {
    isos.add(toIsoDate(d));
    d = DateTime(d.year, d.month, d.day + 1);
  }
  final results = await Future.wait([for (final iso in isos) _fetchOrNull(fetch, iso, dayTimeout)]);
  final days = <PrayerDay>[];
  for (final r in results) {
    if (r != null) days.add(r);
  }
  return prayerLookupFromDays(days);
}
