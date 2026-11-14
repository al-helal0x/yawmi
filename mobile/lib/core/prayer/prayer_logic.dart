// OWNER: Member 4. Pure prayer-time helpers (no Flutter/network): parsing, fallback, "next prayer".
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';

/// Default location when the user has not set one yet (Makkah). Only used until onboarding is done.
const double kDefaultLatitude = 21.4225;
const double kDefaultLongitude = 39.8262;
const int kDefaultPrayerMethod = 3; // Muslim World League (matches user_settings default)

/// The five obligatory prayers (sunrise is shown but is not a prayer).
const List<PrayerName> kObligatoryPrayers = [PrayerName.fajr, PrayerName.dhuhr, PrayerName.asr, PrayerName.maghrib, PrayerName.isha];

/// Display order of the prayer strip.
const List<PrayerName> kPrayerStripOrder = [PrayerName.fajr, PrayerName.sunrise, PrayerName.dhuhr, PrayerName.asr, PrayerName.maghrib, PrayerName.isha];

/// '05:10 (CET)' / '5:10' -> '05:10'. Returns null when no HH:MM can be found.
String? normalizeHhmm(String? raw) {
  if (raw == null) return null;
  final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(raw);
  if (m == null) return null;
  final h = int.parse(m.group(1)!);
  final mi = int.parse(m.group(2)!);
  if (h > 23 || mi > 59) return null;
  return '${h.toString().padLeft(2, '0')}:${m.group(2)}';
}

/// 'YYYY-MM-DD' -> 'DD-MM-YYYY' (Aladhan path format).
String aladhanDate(String iso) {
  final p = iso.split('-');
  return '${p[2]}-${p[1]}-${p[0]}';
}

/// Parses an Aladhan `/v1/timings/...` JSON body. Returns null if any required time is missing.
PrayerDay? prayerDayFromAladhan(Map<String, dynamic> body, {required String date, required double latitude, required double longitude, required int method}) {
  final data = body['data'];
  if (data is! Map) return null;
  final timings = data['timings'];
  if (timings is! Map) return null;
  final t = <String, String>{};
  for (final k in const ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
    final v = normalizeHhmm(timings[k]?.toString());
    if (v == null) return null;
    t[k] = v;
  }
  return PrayerDay.create(
    date: date,
    latitude: latitude,
    longitude: longitude,
    method: method,
    fajr: t['Fajr']!,
    sunrise: t['Sunrise']!,
    dhuhr: t['Dhuhr']!,
    asr: t['Asr']!,
    maghrib: t['Maghrib']!,
    isha: t['Isha']!,
  );
}

/// Static approximate times so the app is usable with no network at all (Demo, first launch offline).
/// Its id starts with [kFallbackPrayerPrefix] so the UI can tell it apart.
const String kFallbackPrayerPrefix = 'fallback-';

PrayerDay fallbackPrayerDay(String date, {double? latitude, double? longitude, int? method}) {
  final now = DateTime.now().toUtc();
  return PrayerDay(
    id: '$kFallbackPrayerPrefix$date',
    userId: '',
    createdAt: now,
    updatedAt: now,
    date: date,
    latitude: latitude ?? kDefaultLatitude,
    longitude: longitude ?? kDefaultLongitude,
    method: method ?? kDefaultPrayerMethod,
    fajr: '05:10',
    sunrise: '06:30',
    dhuhr: '11:40',
    asr: '14:30',
    maghrib: '16:55',
    isha: '18:20',
  );
}

bool isFallbackPrayer(PrayerDay d) => d.id.startsWith(kFallbackPrayerPrefix);

/// True when the cached row can answer for [date]/[method]/(lat,lng) — contract: within 0.05 degrees.
bool prayerCacheMatches(PrayerDay d, {required String date, required int method, required double latitude, required double longitude}) =>
    d.deletedAt == null && d.date == date && d.method == method && (d.latitude - latitude).abs() < 0.05 && (d.longitude - longitude).abs() < 0.05;

String _timeOf(PrayerDay d, PrayerName p) {
  switch (p) {
    case PrayerName.fajr:
      return d.fajr;
    case PrayerName.sunrise:
      return d.sunrise;
    case PrayerName.dhuhr:
      return d.dhuhr;
    case PrayerName.asr:
      return d.asr;
    case PrayerName.maghrib:
      return d.maghrib;
    case PrayerName.isha:
      return d.isha;
  }
}

/// Local DateTime of [p] on the day of [d].
DateTime prayerInstant(PrayerDay d, PrayerName p) => hhmmOn(d.date, _timeOf(d, p));

class NextPrayer {
  const NextPrayer(this.name, this.at);
  final PrayerName name;
  final DateTime at;
}

/// First obligatory prayer after [now]. If today's are over, uses [tomorrow]'s Fajr (or null if unknown).
NextPrayer? nextPrayer(PrayerDay today, DateTime now, {PrayerDay? tomorrow}) {
  for (final p in kObligatoryPrayers) {
    final at = prayerInstant(today, p);
    if (at.isAfter(now)) return NextPrayer(p, at);
  }
  if (tomorrow != null) return NextPrayer(PrayerName.fajr, prayerInstant(tomorrow, PrayerName.fajr));
  return null;
}
