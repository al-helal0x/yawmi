// OWNER: Member 4. Implements contracts/algorithms.md §1 (resolveDay). Pure Dart (no Flutter imports).
import '../../../core/prayer/prayer_logic.dart' show isFallbackPrayer;
import '../../../shared/engine_types.dart';
import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import '../../../shared/time_utils.dart';

/// Prayer time (HH:MM string) for [p] on [prayer].
String prayerTimeOf(PrayerDay prayer, PrayerName p) {
  switch (p) {
    case PrayerName.fajr:
      return prayer.fajr;
    case PrayerName.sunrise:
      return prayer.sunrise;
    case PrayerName.dhuhr:
      return prayer.dhuhr;
    case PrayerName.asr:
      return prayer.asr;
    case PrayerName.maghrib:
      return prayer.maghrib;
    case PrayerName.isha:
      return prayer.isha;
  }
}

/// Resolves the routines + one-off events of [date] into concrete blocks, sorted by start.
///
/// Rules (see contracts/algorithms.md):
///  * routines: active, not deleted, `dayOfWeek == isoDow(date)`, ordered by `sortOrder`.
///  * `after_previous` chains on the end of the previous routine block (even if that block is
///    hidden by an exception); with no previous block the routine is ignored.
///  * end <= start => the end moves to the next day (crosses midnight).
///  * an exception event (`isException`) linked to a routine hides that routine's block for the
///    day; if its status is `skipped` nothing replaces it.
List<ResolvedBlock> resolveDay(
  DateTime date,
  List<Routine> routines,
  List<CalEvent> events,
  PrayerDay prayer,
  UserSettings settings,
) {
  final dateIso = toIsoDate(date);
  final dow = isoDow(date);

  final dayEvents = events.where((e) => e.deletedAt == null && toIsoDate(e.startsAt.toLocal()) == dateIso).toList();
  final hiddenRoutineIds = <String>{
    for (final e in dayEvents)
      if (e.isException && e.routineId != null) e.routineId!,
  };

  final todays = routines.where((r) => r.active && r.deletedAt == null && r.dayOfWeek == dow).toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  final blocks = <ResolvedBlock>[];
  DateTime? previousEnd;

  for (final r in todays) {
    final start = _resolveStart(r, dateIso, prayer, previousEnd);
    if (start == null) continue; // validation error: ignore the block
    final end = _resolveEnd(r, dateIso, prayer, start);
    if (end == null) continue;
    previousEnd = end;
    if (hiddenRoutineIds.contains(r.id)) continue;
    blocks.add(ResolvedBlock(
      routineId: r.id,
      title: r.title,
      kind: r.kind,
      start: start,
      end: end,
      placeId: r.placeId,
      companionGoalId: r.companionGoalId,
    ));
  }

  for (final e in dayEvents) {
    if (e.isException && e.status == EventStatus.skipped) continue; // skipped exception: nothing added
    var start = e.startsAt.toLocal();
    var end = e.endsAt.toLocal();
    final anchor = e.anchorPrayer;
    // Prayer-anchored event (algorithms.md §5): start = prayer + offset, the stored duration is kept.
    // Without real prayer times for the day (approximate fallback) the stored times are used as they are.
    if (anchor != null && !isFallbackPrayer(prayer)) {
      final w = anchoredWindow(date, prayer, anchor, e.anchorOffsetMin, end.difference(start));
      if (w != null) {
        start = w.start;
        end = w.end;
      }
    }
    blocks.add(ResolvedBlock(
      eventId: e.id,
      routineId: e.routineId,
      title: e.title,
      kind: e.kind,
      start: start,
      end: end,
      placeId: e.placeId,
    ));
  }

  // Stable sort by start (ties keep insertion order: routines before events).
  final indexed = [for (var i = 0; i < blocks.length; i++) (i, blocks[i])];
  indexed.sort((a, b) {
    final c = a.$2.start.compareTo(b.$2.start);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final x in indexed) x.$2];
}

DateTime? _resolveStart(Routine r, String dateIso, PrayerDay prayer, DateTime? previousEnd) {
  try {
    switch (r.startMode) {
      case StartMode.fixed:
        if (r.startTime == null) return null;
        return hhmmOn(dateIso, r.startTime!);
      case StartMode.prayerRelative:
        if (r.startPrayer == null) return null;
        return hhmmOn(dateIso, prayerTimeOf(prayer, r.startPrayer!)).add(Duration(minutes: r.startOffsetMin));
      case StartMode.afterPrevious:
        return previousEnd;
    }
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}

DateTime? _resolveEnd(Routine r, String dateIso, PrayerDay prayer, DateTime start) {
  DateTime end;
  try {
    switch (r.endMode) {
      case EndMode.fixed:
        if (r.endTime == null) return null;
        end = hhmmOn(dateIso, r.endTime!);
        break;
      case EndMode.prayerRelative:
        if (r.endPrayer == null) return null;
        end = hhmmOn(dateIso, prayerTimeOf(prayer, r.endPrayer!)).add(Duration(minutes: r.endOffsetMin));
        break;
      case EndMode.duration:
        if (r.durationMin == null) return null;
        end = start.add(Duration(minutes: r.durationMin!));
        break;
    }
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
  if (!end.isAfter(start)) end = end.add(const Duration(days: 1));
  return end;
}

/// Window of a prayer-anchored task on [date]: `start = prayer + offsetMin`, `end = start + duration`.
/// Returns null if the prayer time is unreadable.
({DateTime start, DateTime end})? anchoredWindow(DateTime date, PrayerDay prayer, PrayerName anchor, int offsetMin, Duration duration) {
  try {
    final start = hhmmOn(toIsoDate(date), prayerTimeOf(prayer, anchor)).add(Duration(minutes: offsetMin));
    return (start: start, end: start.add(duration));
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}

/// Short label for a block anchored to a prayer, e.g. "الفجر + 15" / "المغرب − 30" / "الظهر".
String anchorLabel(PrayerName anchor, int offsetMin) {
  if (offsetMin == 0) return anchor.labelAr;
  return '${anchor.labelAr} ${offsetMin > 0 ? '+' : '−'} ${offsetMin.abs()}';
}
