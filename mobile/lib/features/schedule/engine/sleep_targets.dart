// OWNER: Member 4. Phase 3 rule S: bedtime / wake targets, fixed or anchored to a prayer time. Pure Dart.
//   anchored = prayer time of the relevant day + offset (may be negative); `*_prayer == null` = the fixed target.
//   The bedtime target belongs to the night's date; the wake target to the date of `sleep_end`.
import '../../../core/prayer/prayer_logic.dart' show prayerInstant;
import '../../../shared/models/models.dart';
import '../../../shared/time_utils.dart';
import 'compute_gaps.dart' show targetBedtimeOn;

DateTime? _fixedWake(DateTime day, String? hhmm) {
  if (hhmm == null || !RegExp(r'^([01]?\d|2[0-3]):[0-5]\d$').hasMatch(hhmm.trim())) return null;
  return hhmmOn(toIsoDate(day), hhmm.trim());
}

/// True when the user has any bedtime target (fixed or anchored).
bool hasBedtimeTarget(UserSettings s) => s.bedtimePrayer != null || targetBedtimeOn(DateTime(2000), s.targetBedtime) != null;

/// Bedtime instant of the night that starts on [night] using that day's [prayer] times (needed only if anchored).
/// Fixed: `target_bedtime` today when its hour >= 12, otherwise tomorrow (e.g. 00:30). null = no target.
DateTime? bedtimeTargetOn(DateTime night, UserSettings s, PrayerDay? prayer) {
  final p = s.bedtimePrayer;
  if (p != null) {
    if (prayer == null) return null;
    return prayerInstant(prayer, p).add(Duration(minutes: s.bedtimeOffsetMin));
  }
  return targetBedtimeOn(night, s.targetBedtime);
}

/// Wake instant on [day] (the date of `sleep_end`). null = no target.
DateTime? wakeTargetOn(DateTime day, UserSettings s, PrayerDay? prayer) {
  final p = s.wakePrayer;
  if (p != null) {
    if (prayer == null) return null;
    return prayerInstant(prayer, p).add(Duration(minutes: s.wakeOffsetMin));
  }
  return _fixedWake(day, s.targetWakeTime);
}

class NightCheck {
  const NightCheck({required this.nightDate, this.bedtimeDevMin, this.bedtimeMet, this.wakeDevMin, this.wakeMet});
  final String nightDate;

  /// actual - target in minutes (positive = later). null when there is no target.
  final int? bedtimeDevMin;
  final bool? bedtimeMet;
  final int? wakeDevMin;
  final bool? wakeMet;
}

/// Compares one night with THAT night's targets (they move with the prayer times).
/// [prayerFor] returns the prayer times of a date (called for the night date and for the `sleep_end` date).
NightCheck nightCheck({
  required DateTime nightDate,
  required DateTime sleepStart,
  required DateTime sleepEnd,
  required UserSettings settings,
  required PrayerDay? Function(DateTime date) prayerFor,
}) {
  final night = DateTime(nightDate.year, nightDate.month, nightDate.day);
  final endDay = DateTime(sleepEnd.year, sleepEnd.month, sleepEnd.day);
  final bed = bedtimeTargetOn(night, settings, prayerFor(night));
  final wake = wakeTargetOn(endDay, settings, prayerFor(endDay));
  final bd = bed == null ? null : sleepStart.difference(bed).inMinutes;
  final wd = wake == null ? null : sleepEnd.difference(wake).inMinutes;
  return NightCheck(
    nightDate: toIsoDate(night),
    bedtimeDevMin: bd,
    bedtimeMet: bd == null ? null : bd.abs() <= settings.bedtimeToleranceMin,
    wakeDevMin: wd,
    wakeMet: wd == null ? null : wd.abs() <= settings.wakeToleranceMin,
  );
}
