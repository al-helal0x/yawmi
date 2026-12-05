// OWNER: Member 4. Pure helpers for the ONE-routine-over-many-days model (phase 3 §2) and occurrence events (§4).
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import 'engine/resolve_routines.dart';

/// ISO weekdays (Mon=1..Sun=7) -> `days_mask` (bit = isoDow-1).
int maskOfDays(Iterable<int> days) => days.fold(0, (m, d) => m | (1 << (d - 1)));

/// Weekdays a routine runs on: the mask, or the legacy `day_of_week` when the mask is null/0.
Set<int> daysOfRoutine(Routine r) {
  final m = r.daysMask;
  if (m == null || m == 0) return {r.dayOfWeek};
  return {for (var d = 1; d <= 7; d++) if (m & (1 << (d - 1)) != 0) d};
}

/// `day_of_week` stays NOT NULL for old readers: the lowest selected day.
int lowestDay(Set<int> days) => days.reduce((a, b) => a < b ? a : b);

/// The per-day-editable fields of a routine (JSON keys of `day_overrides`).
Map<String, dynamic> baseFieldsOf(Routine r) => {
      'title': r.title,
      'start_mode': r.startMode.wire,
      'start_time': r.startTime,
      'start_prayer': r.startPrayer?.wire,
      'start_offset_min': r.startOffsetMin,
      'end_mode': r.endMode.wire,
      'end_time': r.endTime,
      'end_prayer': r.endPrayer?.wire,
      'end_offset_min': r.endOffsetMin,
      'duration_min': r.durationMin,
    };

/// Same keys, with the weekday override merged in (what the routine really is on [dow]).
Map<String, dynamic> effectiveFieldsOf(Routine r, int dow) {
  final x = effectiveRoutine(r, dow);
  return {
    'title': x.title,
    'start_mode': x.startMode.wire,
    'start_time': x.startTime,
    'start_prayer': x.startPrayer?.wire,
    'start_offset_min': x.startOffsetMin,
    'end_mode': x.endMode.wire,
    'end_time': x.endTime,
    'end_prayer': x.endPrayer?.wire,
    'end_offset_min': x.endOffsetMin,
    'duration_min': x.durationMin,
  };
}

/// Only the keys of [edited] that differ from [base] (what a "this weekday only" edit stores).
Map<String, dynamic> overrideDiff(Map<String, dynamic> base, Map<String, dynamic> edited) => {
      for (final k in kOverrideKeys)
        if (edited.containsKey(k) && edited[k] != base[k]) k: edited[k],
    };

/// New `day_overrides`: keeps untouched weekdays, drops unticked ones (their override goes with the bit), replaces
/// the visited ones by their diff against [base], and writes `active:false` for [offDays].
Map<String, dynamic> buildOverrides({
  required Map<String, dynamic> existing,
  required Set<int> days,
  required Map<String, dynamic> base,
  required Map<int, Map<String, dynamic>> editedByDay,
  required Set<int> offDays,
}) {
  final out = <String, dynamic>{};
  for (final d in (days.toList()..sort())) {
    final cur = existing['$d'];
    Map<String, dynamic> o = cur is Map ? {for (final e in cur.entries) e.key.toString(): e.value} : <String, dynamic>{};
    if (editedByDay.containsKey(d)) {
      o = overrideDiff(base, editedByDay[d]!); // replaces the old field overrides of that weekday
    }
    o.remove('active');
    if (offDays.contains(d)) o['active'] = false;
    if (o.isNotEmpty) out['$d'] = o;
  }
  return out;
}

/// "Finished now" / "finished at HH:MM": the occurrence event of §4. `starts_at`/`ends_at` = the BASELINE plan of that
/// date (effective fields, no learned shift); `actual_*` = what happened. Null when the routine does not run that day.
CalEvent? buildOccurrenceEvent({
  required Routine routine,
  required DateTime date,
  required PrayerDay prayer,
  required DateTime actualStart,
  required DateTime actualEnd,
}) {
  final base = baselineWindow(routine, date, prayer);
  if (base == null) return null;
  final x = effectiveRoutine(routine, date.weekday);
  return CalEvent.create(
    title: x.title,
    kind: routine.kind,
    startsAt: base.start,
    endsAt: base.end,
    status: EventStatus.done,
    routineId: routine.id,
    isException: true,
    placeId: routine.placeId,
    actualStartAt: actualStart,
    actualEndAt: actualEnd,
    fromPlaceId: routine.fromPlaceId,
    toPlaceId: routine.toPlaceId,
  );
}

/// Text for a learned block: "المخطط 20:10 · المتوسط 20:07" (null when there is no shift to show).
String? learnedLabel(DateTime plannedEnd, int shiftMin) {
  if (shiftMin == 0) return null;
  String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  return 'المخطط ${hm(plannedEnd)} · المتوسط ${hm(plannedEnd.add(Duration(minutes: shiftMin)))}';
}

/// Shortcut used by the UI: a block resolved from a routine.
bool isRoutineBlock(ResolvedBlock b) => b.routineId != null && b.eventId == null;
