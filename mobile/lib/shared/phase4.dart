// OWNER: Manager. Dart twin of web/src/shared/constants/phase4.ts (contracts/phase4_prayer.md). Do not edit.
// Plain Dart only (no Flutter imports) so it is unit-testable. The vectors are the judge, not this file.

/// Minimum raw length of a free gap (minutes). One shared value: no local copies in feature code.
const int kMinGapMin = 15;

const List<String> kPrayerKeys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
const List<String> kPrayerVenues = ['mosque_home', 'mosque_campus', 'mosque_travel', 'home'];

class VenueTimes {
  const VenueTimes({required this.prepMin, required this.walkMin, required this.prayerMin, required this.returnMin});
  final int prepMin, walkMin, prayerMin, returnMin;

  VenueTimes copyWith({int? prepMin, int? walkMin, int? prayerMin, int? returnMin}) => VenueTimes(
      prepMin: prepMin ?? this.prepMin, walkMin: walkMin ?? this.walkMin,
      prayerMin: prayerMin ?? this.prayerMin, returnMin: returnMin ?? this.returnMin);

  Map<String, dynamic> toJson() => {'prep_min': prepMin, 'walk_min': walkMin, 'prayer_min': prayerMin, 'return_min': returnMin};

  /// Missing keys fall back to [base].
  static VenueTimes fromJson(Object? j, VenueTimes base) {
    if (j is! Map) return base;
    int pick(String k, int d) => j[k] is num ? (j[k] as num).toInt() : d;
    return VenueTimes(prepMin: pick('prep_min', base.prepMin), walkMin: pick('walk_min', base.walkMin),
        prayerMin: pick('prayer_min', base.prayerMin), returnMin: pick('return_min', base.returnMin));
  }
}

class JumuahTimes {
  const JumuahTimes({required this.times, required this.iqamaOffsetMin});
  final VenueTimes times;
  final int iqamaOffsetMin;
}

class PrayerOverride {
  const PrayerOverride({required this.days, required this.prayers, required this.venue});
  final List<int> days;
  final List<String> prayers;
  final String venue;
}

class PrayerSettings {
  const PrayerSettings({required this.venues, required this.iqamaOffsetMin, required this.jumuah, required this.enabled, required this.venueOverrides});
  final Map<String, VenueTimes> venues;
  final Map<String, int> iqamaOffsetMin;
  final JumuahTimes jumuah;
  final Map<String, bool> enabled;
  final List<PrayerOverride> venueOverrides;

  Map<String, dynamic> toJson() => {
        'venues': {for (final e in venues.entries) e.key: e.value.toJson()},
        'iqama_offset_min': iqamaOffsetMin,
        'jumuah': {...jumuah.times.toJson(), 'iqama_offset_min': jumuah.iqamaOffsetMin},
        'enabled': enabled,
        'venue_overrides': [for (final o in venueOverrides) {'days': o.days, 'prayers': o.prayers, 'venue': o.venue}],
      };
}

const PrayerSettings kDefaultPrayerSettings = PrayerSettings(
  venues: {
    'mosque_home': VenueTimes(prepMin: 5, walkMin: 8, prayerMin: 12, returnMin: 8),
    'mosque_campus': VenueTimes(prepMin: 4, walkMin: 6, prayerMin: 10, returnMin: 6),
    'mosque_travel': VenueTimes(prepMin: 3, walkMin: 5, prayerMin: 10, returnMin: 2),
    'home': VenueTimes(prepMin: 4, walkMin: 0, prayerMin: 10, returnMin: 0),
  },
  iqamaOffsetMin: {'fajr': 20, 'dhuhr': 20, 'asr': 20, 'maghrib': 10, 'isha': 10},
  jumuah: JumuahTimes(times: VenueTimes(prepMin: 10, walkMin: 8, prayerMin: 30, returnMin: 8), iqamaOffsetMin: 15),
  enabled: {'fajr': true, 'dhuhr': true, 'asr': true, 'maghrib': true, 'isha': true},
  venueOverrides: [],
);

/// Per-section merge of a stored `prayer_settings` object over the defaults (missing keys fall back; null = defaults).
PrayerSettings mergedPrayerSettings(Map<String, dynamic>? stored) {
  const d = kDefaultPrayerSettings;
  final s = stored ?? const <String, dynamic>{};
  final venues = Map<String, VenueTimes>.of(d.venues);
  final sv = s['venues'];
  if (sv is Map) {
    for (final k in sv.keys) {
      final key = k.toString();
      venues[key] = VenueTimes.fromJson(sv[k], d.venues[key] ?? d.venues['mosque_home']!);
    }
  }
  final iqama = Map<String, int>.of(d.iqamaOffsetMin);
  final si = s['iqama_offset_min'];
  if (si is Map) {
    for (final k in si.keys) {
      if (si[k] is num) iqama[k.toString()] = (si[k] as num).toInt();
    }
  }
  final en = Map<String, bool>.of(d.enabled);
  final se = s['enabled'];
  if (se is Map) {
    for (final k in se.keys) {
      if (se[k] is bool) en[k.toString()] = se[k] as bool;
    }
  }
  var jumuah = d.jumuah;
  final sj = s['jumuah'];
  if (sj is Map) {
    jumuah = JumuahTimes(
        times: VenueTimes.fromJson(sj, d.jumuah.times),
        iqamaOffsetMin: sj['iqama_offset_min'] is num ? (sj['iqama_offset_min'] as num).toInt() : d.jumuah.iqamaOffsetMin);
  }
  final overrides = <PrayerOverride>[];
  final so = s['venue_overrides'];
  if (so is List) {
    for (final o in so) {
      if (o is! Map) continue;
      overrides.add(PrayerOverride(
          days: [for (final x in (o['days'] as List? ?? const [])) (x as num).toInt()],
          prayers: [for (final x in (o['prayers'] as List? ?? const [])) x.toString()],
          venue: (o['venue'] ?? 'mosque_home').toString()));
    }
  }
  return PrayerSettings(venues: venues, iqamaOffsetMin: iqama, jumuah: jumuah, enabled: en, venueOverrides: overrides);
}

/// Venue for an ISO weekday and prayer: later overrides win, default `mosque_home`.
String venueFor(int isoDow, String prayer, PrayerSettings ps) {
  var v = 'mosque_home';
  for (final o in ps.venueOverrides) {
    if (o.days.contains(isoDow) && o.prayers.contains(prayer)) v = o.venue;
  }
  return v;
}

/// Median of integers, rounded half UP (rule C). [values] must not be empty.
int medianHalfUp(List<int> values) {
  final v = List<int>.of(values)..sort();
  final n = v.length;
  if (n.isOdd) return v[(n - 1) ~/ 2];
  return (v[n ~/ 2 - 1] + v[n ~/ 2] + 1) ~/ 2;
}
