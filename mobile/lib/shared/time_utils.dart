// OWNER: Manager. Engine math uses the DEVICE-LOCAL timezone (assumed = user's timezone).
String toIsoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// ISO day of week: 1=Mon ... 7=Sun (same as DateTime.weekday).
int isoDow(DateTime d) => d.weekday;

/// '2026-11-15' + '05:30' -> local DateTime
DateTime hhmmOn(String dateIso, String hhmm) {
  final p = dateIso.split('-').map(int.parse).toList();
  final t = hhmm.split(':').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2], t[0], t[1]);
}

DateTime startOfWeek(DateTime d, int weekStartIso) {
  final diff = (d.weekday - weekStartIso + 7) % 7;
  return DateTime(d.year, d.month, d.day - diff);
}
