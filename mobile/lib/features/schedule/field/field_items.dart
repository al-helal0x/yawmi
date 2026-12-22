// OWNER: Member 4. The glue of contracts/phase4_field.md §3: turns the day plans, the events, the sleep logs and the
// settings into the `items` of `pendingQuestions`, and remembers what is needed to write an answer. Pure Dart.
import '../../../shared/engine_types.dart';
import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import '../../../shared/phase4.dart';
import '../../../shared/time_utils.dart';
import '../engine/prayer_blocks.dart';
import '../engine/resolve_routines.dart' show prayerTimeOf;
import '../engine/sleep_targets.dart' show bedtimeTargetOn, wakeTargetOn;
import '../schedule_strings.dart';
import 'field_logic.dart';
import '../../settings/prayer_settings_logic.dart' show newestSettings;

/// Minutes of [t] since the local midnight of [day] (wall clock; yesterday is negative).
int minuteOfDay(DateTime day, DateTime t) => DateTime.utc(t.year, t.month, t.day, t.hour, t.minute).difference(DateTime.utc(day.year, day.month, day.day)).inMinutes;

/// The inverse of [minuteOfDay].
DateTime atMinute(DateTime day, int minute) => DateTime(day.year, day.month, day.day, 0, minute);

/// What a prayer measurement needs: the venue of the block and its CURRENT times (weights of the split).
class PrayerMeasure {
  const PrayerMeasure({required this.venue, required this.walkMin, required this.prayerMin, required this.returnMin});
  final String venue;
  final int walkMin;
  final int prayerMin;
  final int returnMin;
}

/// Everything needed to write the answer of one item.
class FieldContext {
  const FieldContext({
    required this.ref,
    required this.kind,
    required this.title,
    required this.date,
    this.routine,
    this.plannedStart,
    this.plannedEnd,
    this.prayer,
    this.adhan,
    this.legalEnd,
    this.measure,
    this.plannedBedtime,
  });

  final String ref;

  /// kItemBlock | kItemPrayer | kItemWake
  final String kind;
  final String title;

  /// The day the item belongs to (midnight).
  final DateTime date;

  // block
  final Routine? routine;
  final DateTime? plannedStart;
  final DateTime? plannedEnd;

  // prayer: the wire name, the adhan and the end of its legal time (the explicit event must start inside)
  final String? prayer;
  final DateTime? adhan;
  final DateTime? legalEnd;
  final PrayerMeasure? measure; // null = nothing to measure (home venue, Friday dhuhr)

  // wake
  final DateTime? plannedBedtime;
}

class FieldSnapshot {
  const FieldSnapshot({required this.today, required this.items, required this.contexts, required this.prayerEndMin});
  static FieldSnapshot empty(DateTime today) => FieldSnapshot(today: today, items: const [], contexts: const {}, prayerEndMin: const {});
  final DateTime today;
  final List<FieldItem> items;
  final Map<String, FieldContext> contexts;

  /// Minute (of today) at which each prayer's block ends: feeds "tasks of this moment".
  final Map<String, int> prayerEndMin;
}

String blockRef(String routineId, DateTime day) => '$routineId:${toIsoDate(day)}';
String prayerRef(DateTime day, String prayer) => '${toIsoDate(day)}:$prayer';
String wakeRef(DateTime day) => toIsoDate(day);

/// The refs the person chose to skip: the keys of `field_state.skipped` (tolerant of anything else).
Set<String> skippedRefs(UserSettings s) {
  final raw = s.fieldState['skipped'];
  return raw is Map ? {for (final k in raw.keys) k.toString()} : <String>{};
}

DateTime? _legalEnd(String prayer, DateTime day, PrayerDay times, DateTime windowEnd) {
  DateTime at(PrayerName p) => hhmmOn(toIsoDate(day), prayerTimeOf(times, p));
  try {
    switch (prayer) {
      case 'fajr':
        return at(PrayerName.sunrise);
      case 'dhuhr':
        return at(PrayerName.asr);
      case 'asr':
        return at(PrayerName.maghrib);
      case 'maghrib':
        return at(PrayerName.isha);
      default:
        return windowEnd;
    }
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}

PrayerMeasure? _measureOf(DateTime day, String prayer, UserSettings settings) {
  final ps = mergedPrayerSettings(settings.prayerSettings);
  if (prayer == 'dhuhr' && day.weekday == DateTime.friday) return null; // the Jumuah khutbah would skew a mosque's averages
  final venue = venueFor(isoDow(day), prayer, ps);
  if (venue == 'home') return null;
  final t = ps.venues[venue];
  if (t == null) return null;
  return PrayerMeasure(venue: venue, walkMin: t.walkMin, prayerMin: t.prayerMin, returnMin: t.returnMin);
}

/// Builds the items of today (and yesterday's blocks). [generated] = the generated prayers of today
/// (`computePrayerBlocks`), null when generation is off. Nothing here depends on the clock.
FieldSnapshot buildFieldSnapshot({
  required DateTime today,
  required List<ResolvedBlock> todayBlocks,
  required List<ResolvedBlock> yesterdayBlocks,
  required List<Routine> routines,
  required List<CalEvent> events,
  required PrayerBlocksResult? generated,
  required PrayerDay prayerToday,
  required PrayerDay? prayerYesterday,
  required UserSettings settings,
  required List<SleepLog> sleepLogs,
  required DateTime windowEnd,
}) {
  final day = DateTime(today.year, today.month, today.day);
  final yesterday = DateTime(day.year, day.month, day.day - 1);
  final items = <FieldItem>[];
  final contexts = <String, FieldContext>{};
  final prayerEnd = <String, int>{};
  final liveEvents = [for (final e in events) if (e.deletedAt == null) e];

  // ---- blocks: occurrences of routines of an asked kind, today and yesterday
  final answered = <String>{
    for (final e in liveEvents)
      if (e.isException && e.routineId != null && (e.status == EventStatus.done || e.status == EventStatus.skipped)) '${e.routineId}:${toIsoDate(e.startsAt.toLocal())}'
  };
  for (final d in [yesterday, day]) {
    final blocks = d == day ? todayBlocks : yesterdayBlocks;
    for (final b in blocks) {
      final id = b.routineId;
      if (b is GeneratedPrayerBlock || id == null || !kAskedBlockKinds.contains(b.kind.wire)) continue;
      final routine = routines.where((r) => r.id == id).firstOrNull;
      if (routine == null || routine.anchorRoutineId != null) continue;
      final ref = blockRef(id, d);
      if (contexts.containsKey(ref)) continue;
      items.add(FieldItem.block(ref: ref, blockKind: b.kind.wire, endMin: minuteOfDay(day, b.end), state: answered.contains(ref) ? kStateAnswered : kStateOpen));
      contexts[ref] = FieldContext(ref: ref, kind: kItemBlock, title: b.title, date: d, routine: routine, plannedStart: b.start, plannedEnd: b.end);
    }
  }

  // ---- prayers: an explicit prayer event of today, else the generated block
  final prayerEvents = [
    for (final e in liveEvents)
      if (e.kind == BlockKind.prayer && e.status != EventStatus.skipped && toIsoDate(e.startsAt.toLocal()) == toIsoDate(day)) e
  ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  for (final p in kPrayerKeys) {
    final adhan = _adhan(p, day, prayerToday);
    final legalEnd = adhan == null ? null : _legalEnd(p, day, prayerToday, windowEnd);
    if (adhan == null || legalEnd == null) continue;
    final ref = prayerRef(day, p);
    final title = ScheduleStrings.generatedPrayerTitle(p);
    final ev = prayerEvents.where((e) {
      final s = e.startsAt.toLocal();
      return !s.isBefore(adhan) && s.isBefore(legalEnd);
    }).firstOrNull;
    final measure = _measureOf(day, p, settings);
    if (ev != null) {
      final state = (ev.actualEndAt != null || ev.status == EventStatus.done) ? kStateAnswered : (ev.actualStartAt != null ? kStateDeparted : kStateNone);
      items.add(FieldItem.prayer(ref: ref, startMin: minuteOfDay(day, ev.startsAt.toLocal()), endMin: minuteOfDay(day, ev.endsAt.toLocal()), state: state));
      contexts[ref] = FieldContext(ref: ref, kind: kItemPrayer, title: title, date: day, plannedStart: ev.startsAt.toLocal(), plannedEnd: ev.endsAt.toLocal(), prayer: p, adhan: adhan, legalEnd: legalEnd, measure: measure);
      prayerEnd[p] = minuteOfDay(day, (ev.actualEndAt ?? ev.endsAt).toLocal());
      continue;
    }
    final g = generated?.generated.where((x) => x.prayer == p && x.visible.isNotEmpty).firstOrNull;
    if (g == null) continue;
    items.add(FieldItem.prayer(ref: ref, startMin: minuteOfDay(day, g.start), endMin: minuteOfDay(day, g.end), state: kStateNone));
    contexts[ref] = FieldContext(ref: ref, kind: kItemPrayer, title: title, date: day, plannedStart: g.start, plannedEnd: g.end, prayer: p, adhan: adhan, legalEnd: legalEnd, measure: measure);
    prayerEnd[p] = minuteOfDay(day, g.end);
  }

  // ---- wake: the planned wake of today (sleep anchor rules)
  final wake = wakeTargetOn(day, settings, prayerToday);
  if (wake != null) {
    final ref = wakeRef(day);
    final done = sleepLogs.any((l) => l.deletedAt == null && toIsoDate(l.sleepEnd.toLocal()) == toIsoDate(day));
    items.add(FieldItem.wake(ref: ref, wakeMin: minuteOfDay(day, wake), state: done ? kStateAnswered : kStateOpen));
    contexts[ref] = FieldContext(ref: ref, kind: kItemWake, title: '', date: day, plannedBedtime: bedtimeTargetOn(yesterday, settings, prayerYesterday));
  }

  return FieldSnapshot(today: day, items: items, contexts: contexts, prayerEndMin: prayerEnd);
}

DateTime? _adhan(String prayer, DateTime day, PrayerDay times) {
  try {
    return hhmmOn(toIsoDate(day), prayerTimeOf(times, PrayerName.fromWire(prayer)));
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}

/// The open tasks of [today] tied to a prayer, for `tasksForMoment` (the glue filter of the contract).
List<MomentTask> momentTasksOf(Iterable<Idea> ideas, DateTime today) {
  final iso = toIsoDate(today);
  return [
    for (final i in ideas)
      if (i.deletedAt == null &&
          i.kind == IdeaKind.task &&
          (i.status == IdeaStatus.inbox || i.status == IdeaStatus.active) &&
          i.remindDate == iso &&
          i.remindPrayer != null)
        MomentTask(id: i.id, prayer: i.remindPrayer!.wire, priority: i.priority, group: i.groupName)
  ];
}

/// The newest settings row (the one field mode reads and writes).
UserSettings? fieldSettingsRow(Iterable<UserSettings> rows) => newestSettings(rows);
