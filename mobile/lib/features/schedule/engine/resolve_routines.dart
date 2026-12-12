// OWNER: Member 4. Implements contracts/algorithms.md §1 (resolveDay). Pure Dart (no Flutter imports).
import '../../../core/prayer/prayer_logic.dart' show isFallbackPrayer;
import '../../../shared/engine_types.dart';
import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import '../../../shared/time_utils.dart';
import 'compute_gaps.dart' show dayBounds;
import 'prayer_blocks.dart';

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

/// Rule R (phase 3): does [r] run on ISO weekday [dow]? `days_mask` (bit = isoDow-1) when set, else the legacy
/// `day_of_week`; a per-weekday override with `active: false` switches that weekday off.
bool routineApplies(Routine r, int dow) {
  if (!r.active || r.deletedAt != null) return false;
  final mask = r.daysMask;
  final onDay = (mask != null && mask != 0) ? (mask & (1 << (dow - 1))) != 0 : r.dayOfWeek == dow;
  if (!onDay) return false;
  final o = r.dayOverrides['$dow'];
  return !(o is Map && o['active'] == false);
}

/// The fields that matter for a day: routine fields shallow-merged with `day_overrides[dow]` (`active` is not merged).
class EffectiveRoutine {
  const EffectiveRoutine({
    required this.title,
    required this.startMode,
    required this.startTime,
    required this.startPrayer,
    required this.startOffsetMin,
    required this.endMode,
    required this.endTime,
    required this.endPrayer,
    required this.endOffsetMin,
    required this.durationMin,
  });
  final String title;
  final StartMode startMode;
  final String? startTime;
  final PrayerName? startPrayer;
  final int startOffsetMin;
  final EndMode endMode;
  final String? endTime;
  final PrayerName? endPrayer;
  final int endOffsetMin;
  final int? durationMin;
}

/// Override keys allowed by the contract (everything except `active`).
const Set<String> kOverrideKeys = {
  'title', 'start_mode', 'start_time', 'start_prayer', 'start_offset_min',
  'end_mode', 'end_time', 'end_prayer', 'end_offset_min', 'duration_min', //
};

EffectiveRoutine effectiveRoutine(Routine r, int dow) {
  final raw = r.dayOverrides['$dow'];
  final o = raw is Map ? raw : const <dynamic, dynamic>{};
  bool has(String k) => kOverrideKeys.contains(k) && o.containsKey(k);
  PrayerName? prayer(String k, PrayerName? base) => has(k) ? (o[k] == null ? null : PrayerName.fromWire(o[k] as String)) : base;
  return EffectiveRoutine(
    title: has('title') ? o['title'] as String : r.title,
    startMode: has('start_mode') ? StartMode.fromWire(o['start_mode'] as String) : r.startMode,
    startTime: has('start_time') ? o['start_time'] as String? : r.startTime,
    startPrayer: prayer('start_prayer', r.startPrayer),
    startOffsetMin: has('start_offset_min') ? (o['start_offset_min'] as num).toInt() : r.startOffsetMin,
    endMode: has('end_mode') ? EndMode.fromWire(o['end_mode'] as String) : r.endMode,
    endTime: has('end_time') ? o['end_time'] as String? : r.endTime,
    endPrayer: prayer('end_prayer', r.endPrayer),
    endOffsetMin: has('end_offset_min') ? (o['end_offset_min'] as num).toInt() : r.endOffsetMin,
    durationMin: has('duration_min') ? (o['duration_min'] as num?)?.toInt() : r.durationMin,
  );
}

// ---------------------------------------------------------------- rule L: learned averages

const int kLearnWindow = 8;
const int kLearnOutlierMin = 90;
const int kLearnMinEndAfterStartMin = 5;

int _floorDiv(int a, int b) => (a - (a % b)) ~/ b; // b > 0; a % b is never negative in Dart

/// Shift (minutes) of the finish time learned from [deviations] (oldest first, minutes, negative = finished early):
/// |d| > 90 ignored, last 8 kept, a leading 0 (the plan itself) while fewer than 8, `floor((2S+n)/(2n))` in integers
/// (round half UP — never `round()`, which differs on negative halves).
int learnedShift(List<int> deviations) {
  final d = [for (final x in deviations) if (x.abs() <= kLearnOutlierMin) x];
  final vals = d.length >= kLearnWindow ? d.sublist(d.length - kLearnWindow) : [0, ...d];
  final n = vals.length;
  final s = vals.fold<int>(0, (a, b) => a + b);
  return _floorDiv(2 * s + n, 2 * n);
}

/// Deviations (actual_end - planned ends_at, minutes) of the `done` occurrence events of routine [routineId] that fell
/// on ISO weekday [dow], oldest first. Learning key = (routine, weekday).
///
/// [before]: only occurrences dated STRICTLY BEFORE this calendar day count (a later or same-day occurrence never
/// changes an earlier day: what happened on a day is not a prediction for that day). `null` = no limit.
List<int> occurrenceDeviations(String routineId, int dow, Iterable<CalEvent> events, {DateTime? before}) {
  final limit = before == null ? null : toIsoDate(before);
  final obs = <(DateTime, int)>[];
  for (final e in events) {
    final actual = e.actualEndAt;
    if (e.routineId != routineId || !e.isException || e.status != EventStatus.done || actual == null || e.deletedAt != null) continue;
    final planned = e.startsAt.toLocal();
    if (isoDow(planned) != dow) continue;
    if (limit != null && toIsoDate(planned).compareTo(limit) >= 0) continue;
    obs.add((e.startsAt, actual.difference(e.endsAt).inMinutes));
  }
  obs.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final o in obs) o.$2];
}

/// Learned shift of [r] for weekday [dow] (0 when learning is off or there is nothing to learn); see [before].
int learnedShiftFor(Routine r, int dow, Iterable<CalEvent> events, {DateTime? before}) =>
    r.learn ? learnedShift(occurrenceDeviations(r.id, dow, events, before: before)) : 0;

// ---------------------------------------------------------------- resolveDay

({DateTime start, DateTime end})? _routineWindow(EffectiveRoutine x, String dateIso, PrayerDay prayer, DateTime? previousEnd) {
  try {
    DateTime start;
    switch (x.startMode) {
      case StartMode.fixed:
        if (x.startTime == null) return null;
        start = hhmmOn(dateIso, x.startTime!);
        break;
      case StartMode.prayerRelative:
        if (x.startPrayer == null) return null;
        start = hhmmOn(dateIso, prayerTimeOf(prayer, x.startPrayer!)).add(Duration(minutes: x.startOffsetMin));
        break;
      case StartMode.afterPrevious:
        if (previousEnd == null) return null;
        start = previousEnd;
        break;
    }
    DateTime end;
    switch (x.endMode) {
      case EndMode.fixed:
        if (x.endTime == null) return null;
        end = hhmmOn(dateIso, x.endTime!);
        break;
      case EndMode.prayerRelative:
        if (x.endPrayer == null) return null;
        end = hhmmOn(dateIso, prayerTimeOf(prayer, x.endPrayer!)).add(Duration(minutes: x.endOffsetMin));
        break;
      case EndMode.duration:
        if (x.durationMin == null) return null;
        end = start.add(Duration(minutes: x.durationMin!));
        break;
    }
    if (!end.isAfter(start)) end = end.add(const Duration(days: 1));
    return (start: start, end: end);
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}

/// BASELINE plan of [r] on [date]: effective fields (rule R) without any learned shift. This is what an occurrence
/// event stores in `starts_at`/`ends_at`. null if the routine does not run that day or its data is unreadable.
({DateTime start, DateTime end})? baselineWindow(Routine r, DateTime date, PrayerDay prayer, {DateTime? previousEnd}) {
  final dow = isoDow(date);
  if (r.anchorRoutineId != null) return null; // a trip leg follows its anchor (rule T): no baseline of its own
  if (!routineApplies(r, dow)) return null;
  return _routineWindow(effectiveRoutine(r, dow), toIsoDate(date), prayer, previousEnd);
}

/// Rule T: when the anchor's own block is replaced by an exception event of that day, a `done` or `planned` one does
/// NOT hide the legs: they glue to that event's effective times (`actual_* ?? planned`). A `skipped` one (or a missing
/// anchor routine) hides them. Returns the effective window as a block, or null.
ResolvedBlock? _replacedAnchor(String anchorId, List<Routine> routines, List<CalEvent> dayEvents, int dow) {
  CalEvent? ev;
  for (final e in dayEvents) {
    if (e.isException && e.routineId == anchorId) ev = e; // the last one wins (as the reference)
  }
  if (ev == null || ev.status == EventStatus.skipped) return null;
  final base = routines.where((r) => r.id == anchorId && r.anchorRoutineId == null).firstOrNull;
  if (base == null || !routineApplies(base, dow)) return null;
  return ResolvedBlock(
    eventId: ev.id,
    routineId: anchorId,
    title: ev.title,
    kind: ev.kind,
    start: (ev.actualStartAt ?? ev.startsAt).toLocal(),
    end: (ev.actualEndAt ?? ev.endsAt).toLocal(),
  );
}

/// Resolves the routines + one-off events of [date] into concrete blocks, sorted by start.
///
///  * rule R: a routine runs when `days_mask` has the weekday (or legacy `day_of_week`) and its override is not
///    `active:false`; its fields are merged with `day_overrides[weekday]`.
///  * rule L: with `learn` on, the finish time moves by the learned shift (from [events] — pass ALL events, the
///    history is needed) when the result stays at least 5 minutes after the start.
///  * `after_previous` chains on the end of the previous routine block (even if hidden by an exception); with no
///    previous block the routine is ignored. end <= start => the end moves to the next day.
///  * an exception event (`isException`) linked to a routine hides that routine's block for the day; `skipped`
///    adds nothing; otherwise the event is shown with `actual_* ?? planned` times.
///  * rule P (phase 4): when `settings.prayerSettings` is not null, the visible segments of the generated prayer
///    blocks ([GeneratedPrayerBlock]) join the result. They never take a minute from the blocks above.
List<ResolvedBlock> resolveDay(
  DateTime date,
  List<Routine> routines,
  List<CalEvent> events,
  PrayerDay prayer,
  UserSettings settings, {
  bool applyLearning = true,
}) {
  final dateIso = toIsoDate(date);
  final dow = isoDow(date);

  final dayEvents = events.where((e) => e.deletedAt == null && toIsoDate(e.startsAt.toLocal()) == dateIso).toList();
  final hiddenRoutineIds = <String>{
    for (final e in dayEvents)
      if (e.isException && e.routineId != null) e.routineId!,
  };

  // Trip legs (rule T) are resolved after their anchors; they never take part in the after_previous chain.
  final todays = routines.where((r) => r.anchorRoutineId == null && routineApplies(r, dow)).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  final blocks = <ResolvedBlock>[];
  final shown = <String, ResolvedBlock>{}; // displayed routine blocks by routine id (anchors for rule T)
  DateTime? previousEnd;

  for (final r in todays) {
    final x = effectiveRoutine(r, dow);
    final w = _routineWindow(x, dateIso, prayer, previousEnd);
    if (w == null) continue; // validation error: ignore the block
    var end = w.end;
    if (applyLearning && r.learn) {
      final shift = learnedShift(occurrenceDeviations(r.id, dow, events, before: date)); // strictly earlier days only
      if (shift != 0 && !end.add(Duration(minutes: shift)).isBefore(w.start.add(const Duration(minutes: kLearnMinEndAfterStartMin)))) {
        end = end.add(Duration(minutes: shift));
      }
    }
    previousEnd = end;
    if (hiddenRoutineIds.contains(r.id)) continue;
    final block = ResolvedBlock(
      routineId: r.id,
      title: x.title,
      kind: r.kind,
      start: w.start,
      end: end,
      placeId: r.placeId,
      companionGoalId: r.companionGoalId,
    );
    shown[r.id] = block;
    blocks.add(block);
  }

  // Rule T: a leg glued to its anchor. before: ends where the anchor starts; after: starts where it ends. It runs on
  // the anchor's days with the anchor's EFFECTIVE (overridden / learned) times; only `active` and `duration_min` of
  // its own day override count. Hidden when the anchor is hidden/skipped/missing, or its own exception hides it.
  final legs = routines.where((r) => r.anchorRoutineId != null && r.active && r.deletedAt == null).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  for (final leg in legs) {
    final anchor = shown[leg.anchorRoutineId] ?? _replacedAnchor(leg.anchorRoutineId!, routines, dayEvents, dow);
    if (anchor == null || hiddenRoutineIds.contains(leg.id)) continue;
    final raw = leg.dayOverrides['$dow'];
    final ov = raw is Map ? raw : const <dynamic, dynamic>{};
    if (ov['active'] == false) continue;
    final dur = (ov['duration_min'] as num?)?.toInt() ?? leg.durationMin;
    if (dur == null || dur <= 0) continue;
    final before = leg.anchorSide == 'before';
    blocks.add(ResolvedBlock(
      routineId: leg.id,
      title: leg.title,
      kind: leg.kind,
      start: before ? anchor.start.subtract(Duration(minutes: dur)) : anchor.end,
      end: before ? anchor.start : anchor.end.add(Duration(minutes: dur)),
      placeId: leg.placeId,
      companionGoalId: leg.companionGoalId,
    ));
  }

  for (final e in dayEvents) {
    if (e.isException && e.status == EventStatus.skipped) continue; // skipped exception: nothing added
    if (!e.isException && e.status == EventStatus.skipped) continue; // cancelled one-off (phase 3 contract)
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
    // What really happened wins for display and for the ledger.
    start = e.actualStartAt?.toLocal() ?? start;
    end = e.actualEndAt?.toLocal() ?? end;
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

  if (settings.prayerSettings != null) {
    final window = dayBounds(date, prayer, settings);
    blocks.addAll(computePrayerBlocks(
      date: date,
      prayer: prayer,
      explicit: blocks,
      windowStart: window.start,
      windowEnd: window.end,
      prayerSettings: settings.prayerSettings,
    ).blocks);
  }

  // Stable sort by start (ties keep insertion order: routines before events).
  final indexed = [for (var i = 0; i < blocks.length; i++) (i, blocks[i])];
  indexed.sort((a, b) {
    final c = a.$2.start.compareTo(b.$2.start);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final x in indexed) x.$2];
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
