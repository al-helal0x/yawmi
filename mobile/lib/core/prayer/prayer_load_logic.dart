// OWNER: Member 4. Where the prayer times of a day come from (contracts/phase4_field.md §7). Pure Dart.
// There is NO silent fallback to a third-party service: when the Edge Function fails the app uses the cached row of the SAME
// date, and otherwise has no times (no prayer blocks, a neutral note) - nothing is extrapolated.
import '../../shared/models/models.dart';

enum PrayerSource { cache, edge, sameDateCache, direct, none }

class PrayerLoad {
  const PrayerLoad(this.day, this.source);
  final PrayerDay? day;
  final PrayerSource source;

  /// No times at all for that day.
  bool get unavailable => day == null;
}

Future<PrayerDay?> _quiet(Future<PrayerDay?> Function() f) async {
  try {
    return await f();
  } catch (_) {
    return null; // a failing source is just a source that has nothing
  }
}

/// Order: exact cache (date + method + place) -> the Edge Function -> any cached row of the same date -> [direct].
/// [direct] must be null in a real (signed-in) build: it exists only for the Demo, which has no backend to call.
Future<PrayerLoad> resolvePrayerDay({
  required Future<PrayerDay?> Function() cached,
  required Future<PrayerDay?> Function() edge,
  required Future<PrayerDay?> Function() sameDate,
  Future<PrayerDay?> Function()? direct,
}) async {
  final c = await _quiet(cached);
  if (c != null) return PrayerLoad(c, PrayerSource.cache);
  final e = await _quiet(edge);
  if (e != null) return PrayerLoad(e, PrayerSource.edge);
  final s = await _quiet(sameDate);
  if (s != null) return PrayerLoad(s, PrayerSource.sameDateCache);
  if (direct != null) {
    final d = await _quiet(direct);
    if (d != null) return PrayerLoad(d, PrayerSource.direct);
  }
  return const PrayerLoad(null, PrayerSource.none);
}
