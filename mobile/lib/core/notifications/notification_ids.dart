// OWNER: Member 4. Pure helpers for local notifications (no plugin imports => unit-testable).
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';
import '../../features/schedule/engine/sleep_targets.dart' show bedtimeTargetOn;
import '../prayer/prayer_logic.dart';

/// flutter_local_notifications needs a 31-bit int id; derive it from the string id (FNV-1a, stable across runs).
int notificationIdFor(String id) {
  var h = 0x811c9dc5;
  for (final c in id.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h & 0x7fffffff;
}

class PlannedReminder {
  const PlannedReminder({required this.id, required this.title, required this.body, required this.at});
  final String id;
  final String title;
  final String body;
  final DateTime at;
}

/// One reminder per obligatory prayer that is still in the future, [leadMin] minutes before the adhan.
List<PlannedReminder> planPrayerReminders(List<PrayerDay> days, DateTime now, {int leadMin = 0}) {
  final out = <PlannedReminder>[];
  for (final d in days) {
    for (final p in kObligatoryPrayers) {
      final adhan = prayerInstant(d, p);
      final at = adhan.subtract(Duration(minutes: leadMin));
      if (!at.isAfter(now)) continue;
      out.add(PlannedReminder(
        id: 'prayer:${d.date}:${p.wire}',
        title: leadMin == 0 ? 'حان وقت صلاة ${p.labelAr}' : 'صلاة ${p.labelAr} بعد $leadMin دقيقة',
        body: 'الأذان ${_hhmm(adhan)}',
        at: at,
      ));
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// A time range in which no heads-up may fire (a visible generated prayer segment).
typedef QuietSpan = ({DateTime start, DateTime end});

/// [at], or one minute before the quiet range that contains it (ranges are start-inclusive, end-exclusive).
DateTime outsideQuiet(DateTime at, List<QuietSpan> quiet) {
  var t = at;
  var moved = true;
  while (moved) {
    moved = false;
    for (final q in quiet) {
      if (!t.isBefore(q.start) && t.isBefore(q.end)) {
        t = q.start.subtract(const Duration(minutes: 1));
        moved = true;
      }
    }
  }
  return t;
}

/// Heads-up [leadMin] minutes before blocks of the given [kinds] (default: university, course, work).
List<PlannedReminder> planBlockReminders(
  List<ResolvedBlock> blocks,
  DateTime now, {
  int leadMin = 30,
  Set<BlockKind> kinds = const {BlockKind.university, BlockKind.course, BlockKind.work},
  List<QuietSpan> quiet = const [],
}) {
  final out = <PlannedReminder>[];
  for (final b in blocks) {
    if (!kinds.contains(b.kind)) continue;
    final at = outsideQuiet(b.start.subtract(Duration(minutes: leadMin)), quiet);
    if (!at.isAfter(now)) continue;
    final lead = b.start.difference(at).inMinutes;
    final key = b.eventId ?? b.routineId ?? b.title;
    out.add(PlannedReminder(
      id: 'prep:${toIsoDate(b.start)}:$key:${_hhmm(b.start)}',
      title: 'استعد: ${b.title}',
      body: 'يبدأ ${b.title} الساعة ${_hhmm(b.start)} (بعد $lead دقيقة)',
      at: at,
    ));
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// "Bedtime is close" reminders for the next [days] nights, [leadMin] minutes before the bedtime target.
/// The target is fixed (`target_bedtime`) or anchored to a prayer (`bedtime_prayer + offset`, phase 3 rule S): for an
/// anchored target [prayerFor] must return that night's prayer times (null / approximate times => that night is skipped,
/// a wrong alarm is worse than none). One-off notifications re-planned on every run.
List<PlannedReminder> planBedtimeReminders(
  UserSettings settings,
  DateTime now, {
  int days = 7,
  int leadMin = 30,
  PrayerDay? Function(DateTime day)? prayerFor,
  List<QuietSpan> quiet = const [],
}) {
  final out = <PlannedReminder>[];
  for (var i = 0; i < days; i++) {
    final day = DateTime(now.year, now.month, now.day + i);
    PrayerDay? prayer;
    if (settings.bedtimePrayer != null) {
      prayer = prayerFor?.call(day);
      if (prayer == null || isFallbackPrayer(prayer)) continue;
    }
    final bedtime = bedtimeTargetOn(day, settings, prayer);
    if (bedtime == null) {
      if (settings.bedtimePrayer == null) return const []; // no fixed target set
      continue;
    }
    final at = outsideQuiet(bedtime.subtract(Duration(minutes: leadMin)), quiet);
    if (!at.isAfter(now)) continue;
    final lead = bedtime.difference(at).inMinutes;
    out.add(PlannedReminder(
      id: 'bedtime:${toIsoDate(day)}',
      title: 'اقترب موعد النوم',
      body: 'موعد نومك ${_hhmm(bedtime)} (بعد $lead دقيقة)',
      at: at,
    ));
  }
  return out;
}

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
