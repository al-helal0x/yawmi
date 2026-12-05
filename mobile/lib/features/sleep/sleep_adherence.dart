// OWNER: Member 5. contracts/algorithms.md §4 — must match the web `sleepAdherence` (M3) to the minute.
// Pure Dart (no Flutter imports). All times are the device-local wall clock; arithmetic is done on wall-clock
// values so DST shifts can never change a night's result.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../ideas/idea_reminder_logic.dart' show prayerClock;

const int kNapThresholdMin = 180;

/// 'HH:MM' of [prayer] on [dateIso] ('YYYY-MM-DD'), or null when that day's times are unknown.
typedef PrayerTimeLookup = String? Function(String dateIso, PrayerName prayer);

/// Rule S: a target exists when it is anchored to a prayer OR a fixed clock time is set.
bool hasBedtimeTarget(UserSettings s) => s.bedtimePrayer != null || s.targetBedtime != null;
bool hasWakeTarget(UserSettings s) => s.wakePrayer != null || s.targetWakeTime != null;

/// Lookup over cached [PrayerDay] rows (what the app has fetched); null for unknown dates.
PrayerTimeLookup prayerLookupFromDays(Iterable<PrayerDay> days) {
  final byDate = {for (final d in days) d.date: d};
  return (iso, p) {
    final d = byDate[iso];
    return d == null ? null : prayerClock(d, p);
  };
}

class NightAdherence {
  const NightAdherence({
    required this.nightDate,
    required this.durationMin,
    required this.sleepStart,
    required this.sleepEnd,
    this.bedtimeDevMin,
    this.bedtimeMet,
    this.wakeDevMin,
    this.wakeMet,
  });

  /// 'YYYY-MM-DD' — the evening the night belongs to.
  final String nightDate;
  final int durationMin;
  /// Local wall-clock times of the chosen log.
  final DateTime sleepStart;
  final DateTime sleepEnd;
  /// Positive = later than the target. null when no target is set.
  final int? bedtimeDevMin;
  final bool? bedtimeMet;
  final int? wakeDevMin;
  final bool? wakeMet;
}

class Adherence {
  const Adherence({
    required this.nights,
    required this.trackedNights,
    this.bedtimeMetNights,
    this.bedtimeRatePct,
    this.avgBedtimeDevMin,
    this.bedtimeStreak,
    this.wakeMetNights,
  });
  final List<NightAdherence> nights;
  final int trackedNights;
  final int? bedtimeMetNights;
  final int? bedtimeRatePct;
  final int? avgBedtimeDevMin;
  final int? bedtimeStreak;
  final int? wakeMetNights;
}

/// Math.round semantics (half rounds towards +infinity), like the web implementation.
int _roundHalfUp(double x) => (x + 0.5).floor();

DateTime _wall(DateTime d) {
  final l = d.toLocal();
  return DateTime.utc(l.year, l.month, l.day, l.hour, l.minute);
}

String _isoOfWall(DateTime w) =>
    '${w.year.toString().padLeft(4, '0')}-${w.month.toString().padLeft(2, '0')}-${w.day.toString().padLeft(2, '0')}';

DateTime? _parseDay(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime.utc(y, m, d);
}

({int h, int m})? _parseHm(String? s) {
  if (s == null) return null;
  final p = s.split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
  return (h: h, m: m);
}

int _devMin(DateTime actual, DateTime target) => _roundHalfUp(actual.difference(target).inSeconds / 60);

/// Consecutive-calendar-nights streak of met bedtimes ending at the LAST night of [nights]
/// (a missing or missed night breaks it). [nights] must be sorted by date ascending.
int bedtimeStreakOf(List<NightAdherence> nights) {
  var streak = 0;
  DateTime? expected;
  for (var i = nights.length - 1; i >= 0; i--) {
    final n = nights[i];
    final d = _parseDay(n.nightDate);
    if (n.bedtimeMet != true || d == null) break;
    if (expected != null && d != expected) break;
    streak++;
    expected = DateTime.utc(d.year, d.month, d.day - 1);
  }
  return streak;
}

Adherence _summarize(List<NightAdherence> nights, {required bool hasBedtime, required bool hasWake}) {
  final tracked = nights.length;
  int? bedMet, rate, avg, streak, wakeMet;
  if (hasBedtime) {
    bedMet = nights.where((n) => n.bedtimeMet == true).length;
    rate = tracked == 0 ? 0 : _roundHalfUp(100 * bedMet / tracked);
    avg = tracked == 0 ? 0 : _roundHalfUp(nights.fold<int>(0, (s, n) => s + (n.bedtimeDevMin ?? 0)) / tracked);
    streak = bedtimeStreakOf(nights);
  }
  if (hasWake) wakeMet = nights.where((n) => n.wakeMet == true).length;
  return Adherence(
    nights: nights,
    trackedNights: tracked,
    bedtimeMetNights: bedMet,
    bedtimeRatePct: rate,
    avgBedtimeDevMin: avg,
    bedtimeStreak: streak,
    wakeMetNights: wakeMet,
  );
}

/// Bedtime target of the night starting on [day] (UTC-midnight wall date), or null.
/// Anchored (rule S): prayer time of [day] + offset, may pass midnight. Fixed: unchanged §4 rule.
DateTime? _bedtimeTarget(UserSettings s, DateTime day, PrayerTimeLookup? prayer) {
  final p = s.bedtimePrayer;
  if (p != null) {
    final hm = _parseHm(prayer?.call(_isoOfWall(day), p));
    if (hm != null) return day.add(Duration(minutes: hm.h * 60 + hm.m + s.bedtimeOffsetMin));
    // prayer times unknown for that date: fall back to the fixed target when there is one
  }
  final bed = _parseHm(s.targetBedtime);
  if (bed == null) return null;
  // §4: target on the night's date when its hour is >= 12, otherwise on the NEXT calendar day.
  final targetDay = bed.h >= 12 ? day : DateTime.utc(day.year, day.month, day.day + 1);
  return DateTime.utc(targetDay.year, targetDay.month, targetDay.day, bed.h, bed.m);
}

/// Wake target belonging to the date of `sleep_end` ([endDay]), or null.
DateTime? _wakeTarget(UserSettings s, DateTime endDay, PrayerTimeLookup? prayer) {
  final p = s.wakePrayer;
  if (p != null) {
    final hm = _parseHm(prayer?.call(_isoOfWall(endDay), p));
    if (hm != null) return endDay.add(Duration(minutes: hm.h * 60 + hm.m + s.wakeOffsetMin));
  }
  final wake = _parseHm(s.targetWakeTime);
  if (wake == null) return null;
  return DateTime.utc(endDay.year, endDay.month, endDay.day, wake.h, wake.m);
}

/// §4 + rule S: adherence of [logs] (non-deleted sleep logs) to the targets in [s]. Each night is compared with
/// THAT night's target: when a target is anchored to a prayer, [prayer] supplies the prayer times of the relevant day.
Adherence sleepAdherence(UserSettings s, List<SleepLog> logs, {PrayerTimeLookup? prayer}) {
  final hasBed = hasBedtimeTarget(s);
  final hasWake = hasWakeTarget(s);

  // 1+2: drop naps, attribute each log to a night, longest log per night wins.
  final byNight = <String, ({DateTime start, DateTime end, int minutes})>{};
  for (final l in logs) {
    if (l.deletedAt != null) continue;
    final start = _wall(l.sleepStart);
    final end = _wall(l.sleepEnd);
    final minutes = end.difference(start).inMinutes;
    if (minutes < kNapThresholdMin) continue;
    final nightDay = start.hour >= 12 ? DateTime.utc(start.year, start.month, start.day) : DateTime.utc(start.year, start.month, start.day - 1);
    final key = _isoOfWall(nightDay);
    final cur = byNight[key];
    if (cur == null || minutes > cur.minutes || (minutes == cur.minutes && start.isBefore(cur.start))) {
      byNight[key] = (start: start, end: end, minutes: minutes);
    }
  }

  final keys = byNight.keys.toList()..sort();
  final nights = <NightAdherence>[];
  for (final key in keys) {
    final r = byNight[key]!;
    final day = _parseDay(key)!;
    int? bedDev, wakeDev;
    bool? bedMet, wakeMet;
    final bedTarget = hasBed ? _bedtimeTarget(s, day, prayer) : null;
    if (bedTarget != null) {
      bedDev = _devMin(r.start, bedTarget);
      bedMet = bedDev.abs() <= s.bedtimeToleranceMin;
    }
    final endDay = DateTime.utc(r.end.year, r.end.month, r.end.day);
    final wakeTarget = hasWake ? _wakeTarget(s, endDay, prayer) : null;
    if (wakeTarget != null) {
      wakeDev = _devMin(r.end, wakeTarget);
      wakeMet = wakeDev.abs() <= s.wakeToleranceMin;
    }
    nights.add(NightAdherence(
      nightDate: key,
      durationMin: r.minutes,
      sleepStart: r.start,
      sleepEnd: r.end,
      bedtimeDevMin: bedDev,
      bedtimeMet: bedMet,
      wakeDevMin: wakeDev,
      wakeMet: wakeMet,
    ));
  }
  return _summarize(nights, hasBedtime: hasBed, hasWake: hasWake);
}

/// Same targets, restricted to nights whose date is in [fromIso, toIso] (inclusive). Re-computes the summary.
Adherence adherenceInRange(Adherence full, String fromIso, String toIso, {required bool hasBedtime, required bool hasWake}) {
  final subset = [for (final n in full.nights) if (n.nightDate.compareTo(fromIso) >= 0 && n.nightDate.compareTo(toIso) <= 0) n];
  return _summarize(subset, hasBedtime: hasBedtime, hasWake: hasWake);
}

/// Clock label ('HH:MM') of [targetHhmm] shifted by [devMin] minutes (wraps around midnight).
String clockAfter(String targetHhmm, int devMin) {
  final t = _parseHm(targetHhmm);
  if (t == null) return '';
  var total = (t.h * 60 + t.m + devMin) % 1440;
  if (total < 0) total += 1440;
  return '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
}
