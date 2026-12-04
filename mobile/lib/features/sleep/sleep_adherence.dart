// OWNER: Member 5. contracts/algorithms.md §4 — must match the web `sleepAdherence` (M3) to the minute.
// Pure Dart (no Flutter imports). All times are the device-local wall clock; arithmetic is done on wall-clock
// values so DST shifts can never change a night's result.
import '../../shared/models/models.dart';

const int kNapThresholdMin = 180;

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

/// §4: adherence of [logs] (non-deleted sleep logs) to the targets in [s].
Adherence sleepAdherence(UserSettings s, List<SleepLog> logs) {
  final bed = _parseHm(s.targetBedtime);
  final wake = _parseHm(s.targetWakeTime);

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
    if (bed != null) {
      // 3: target on the night's date when its hour is >= 12, otherwise on the NEXT calendar day.
      final targetDay = bed.h >= 12 ? day : DateTime.utc(day.year, day.month, day.day + 1);
      final target = DateTime.utc(targetDay.year, targetDay.month, targetDay.day, bed.h, bed.m);
      bedDev = _devMin(r.start, target);
      bedMet = bedDev.abs() <= s.bedtimeToleranceMin;
    }
    if (wake != null) {
      // 4: wake target on the date of sleep_end.
      final target = DateTime.utc(r.end.year, r.end.month, r.end.day, wake.h, wake.m);
      wakeDev = _devMin(r.end, target);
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
  return _summarize(nights, hasBedtime: bed != null, hasWake: wake != null);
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
