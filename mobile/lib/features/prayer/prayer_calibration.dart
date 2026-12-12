// OWNER: Member 4. Phase 4 rule C (contracts/phase4_prayer.md §6): suggest prayer settings from measurements.
// Pure Dart: no storage, no UI, no sensors. Port of `suggest_prayer_settings` in tools/phase4_reference.py.
import '../../shared/phase4.dart';

/// Smallest number of in-range observations a group needs.
const int kMinObservations = 5;

/// Largest accepted value (minutes) per observation kind; negative values are dropped too.
const Map<String, int> kObservationLimits = {'walk': 60, 'return': 60, 'prayer': 90, 'iqama': 60};

const Map<String, String> _fieldOfKind = {'walk': 'walk_min', 'return': 'return_min', 'prayer': 'prayer_min'};

/// One measurement. `walk` / `return` / `prayer` carry a [venue]; `iqama` carries a [prayer].
class PrayerObservation {
  const PrayerObservation({required this.kind, required this.minutes, this.venue, this.prayer});
  final String kind;
  final int minutes;
  final String? venue;
  final String? prayer;

  static PrayerObservation fromJson(Map<String, dynamic> j) => PrayerObservation(
        kind: j['kind'] as String,
        minutes: (j['minutes'] as num).toInt(),
        venue: j['venue'] as String?,
        prayer: j['prayer'] as String?,
      );
}

class CalibrationGroup {
  const CalibrationGroup({required this.group, required this.n, this.median, this.current});
  final String group;
  final int n;
  final int? median;
  final int? current;

  Map<String, dynamic> toJson() => {
        'group': group,
        'n': n,
        if (median != null) 'median': median,
        if (current != null) 'current': current,
      };
}

class CalibrationResult {
  const CalibrationResult({required this.suggestions, required this.unchanged, required this.insufficient});
  final List<CalibrationGroup> suggestions;
  final List<CalibrationGroup> unchanged;
  final List<CalibrationGroup> insufficient;

  Map<String, dynamic> toJson() => {
        'suggestions': [for (final g in suggestions) g.toJson()],
        'unchanged': [for (final g in unchanged) g.toJson()],
        'insufficient': [for (final g in insufficient) g.toJson()],
      };
}

int? _currentValue(PrayerSettings ps, String group) {
  final parts = group.split('.');
  if (parts[0] == 'iqama') return ps.iqamaOffsetMin[parts[1]];
  final v = ps.venues[parts[0]];
  if (v == null) return null;
  if (parts[1] == 'walk_min') return v.walkMin;
  if (parts[1] == 'return_min') return v.returnMin;
  return v.prayerMin;
}

/// [current] = the stored `prayer_settings` (null or `{}` = the defaults).
/// Observations of an unknown kind, venue or prayer are ignored.
CalibrationResult suggestPrayerSettings(List<PrayerObservation> observations, Map<String, dynamic>? current) {
  final ps = mergedPrayerSettings(current);
  final groups = <String, List<int>>{};
  for (final o in observations) {
    final limit = kObservationLimits[o.kind];
    if (limit == null || o.minutes < 0 || o.minutes > limit) continue;
    final String key;
    if (o.kind == 'iqama') {
      if (!kPrayerKeys.contains(o.prayer)) continue;
      key = 'iqama.${o.prayer}';
    } else {
      if (!kPrayerVenues.contains(o.venue)) continue;
      key = '${o.venue}.${_fieldOfKind[o.kind]}';
    }
    groups.putIfAbsent(key, () => <int>[]).add(o.minutes);
  }

  final suggestions = <CalibrationGroup>[];
  final unchanged = <CalibrationGroup>[];
  final insufficient = <CalibrationGroup>[];
  for (final key in groups.keys.toList()..sort()) {
    final values = groups[key]!;
    if (values.length < kMinObservations) {
      insufficient.add(CalibrationGroup(group: key, n: values.length));
      continue;
    }
    final median = medianHalfUp(values);
    final now = _currentValue(ps, key);
    if (median == now) {
      unchanged.add(CalibrationGroup(group: key, n: values.length, median: median));
    } else {
      suggestions.add(CalibrationGroup(group: key, n: values.length, median: median, current: now));
    }
  }
  return CalibrationResult(suggestions: suggestions, unchanged: unchanged, insufficient: insufficient);
}
