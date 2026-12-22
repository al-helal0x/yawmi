// OWNER: Member 4. What an answer writes (contracts/phase4_field.md §4, §5). Pure Dart over the repositories, so it runs
// offline (written locally, synced by the existing path) and is unit-tested with in-memory repos.
// EVERY write is idempotent: the same answer twice finds the rows it wrote the first time and updates them.
import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import '../../../shared/repo.dart';
import '../../../shared/time_utils.dart';
import '../../prayer/prayer_observation_log.dart';
import '../../settings/prayer_settings_logic.dart' show newestSettings;
import '../routine_logic.dart' show buildOccurrenceEvent;
import '../schedule_strings.dart';
import 'field_items.dart';
import 'field_logic.dart';

/// `field_state.skipped` entries older than this are dropped when writing.
const int kSkippedKeepDays = 14;

/// Fallback length of a night when the planned bedtime is unknown (or after the wake time).
const int kDefaultSleepMin = 480;

String _utc(DateTime d) => d.toUtc().toIso8601String();

class FieldWriter {
  FieldWriter({required this.events, required this.activities, required this.sleepLogs, required this.settings, this.observations, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Repo<CalEvent> events;
  final Repo<Activity> activities;
  final Repo<SleepLog> sleepLogs;
  final Repo<UserSettings> settings;
  final PrayerObservationLog? observations;
  final DateTime Function() _clock;

  DateTime get now => _clock();

  // ------------------------------------------------------------ settings: skip and the switch

  /// "تخطَّ": no effect, the question is never asked again.
  Future<void> skip(String ref) async {
    final row = newestSettings(await settings.list()) ?? UserSettings.create();
    final state = Map<String, dynamic>.from(row.fieldState);
    final skipped = pruneSkipped(state['skipped'], now);
    skipped[ref] = _utc(now);
    state['skipped'] = skipped;
    await settings.upsert(row.copyWithJson({'field_state': state}));
  }

  // ------------------------------------------------------------ "what did you do?"

  Future<CalEvent?> _occurrenceOf(String routineId, DateTime date) async {
    final iso = toIsoDate(date);
    CalEvent? found;
    for (final e in await events.list()) {
      if (e.deletedAt == null && e.isException && e.routineId == routineId && toIsoDate(e.startsAt.toLocal()) == iso) found = e;
    }
    return found;
  }

  /// [ctx] = a block item. For `other` pass [title] (+ [goal] or the copied [domain]); for `outside` the typed
  /// [title] and [domain]. [prayerOfDate] = the prayer times of the block's day (the baseline plan needs them).
  Future<void> answerBlock({
    required FieldContext ctx,
    required BlockAnswerKind answer,
    required EndChoice endChoice,
    int? atEndMin,
    required PrayerDay prayerOfDate,
    Goal? goal,
    String? title,
    GoalDomain domain = GoalDomain.other,
  }) async {
    final routine = ctx.routine;
    final ps = ctx.plannedStart;
    final pe = ctx.plannedEnd;
    if (routine == null || ps == null || pe == null) return;
    final day = ctx.date;
    final w = blockAnswer(
      answer: answer,
      plannedStart: minuteOfDay(day, ps),
      plannedEnd: minuteOfDay(day, pe),
      now: minuteOfDay(day, now),
      endChoice: endChoice,
      atEnd: atEndMin,
    );

    // the occurrence event of this routine and day (the existing rule: actual ?? planned)
    final actualStart = w.actualStart == null ? null : atMinute(day, w.actualStart!);
    final actualEnd = w.actualEnd == null ? null : atMinute(day, w.actualEnd!);
    final existing = await _occurrenceOf(routine.id, day);
    CalEvent event;
    final patch = <String, dynamic>{
      'status': w.eventStatus,
      'actual_start_at': actualStart == null ? null : _utc(actualStart),
      'actual_end_at': actualEnd == null ? null : _utc(actualEnd),
    };
    if (existing != null) {
      event = await events.upsert(existing.copyWithJson(patch));
    } else {
      final base = buildOccurrenceEvent(routine: routine, date: day, prayer: prayerOfDate, actualStart: ps, actualEnd: pe) ??
          CalEvent.create(title: ctx.title, kind: routine.kind, startsAt: ps, endsAt: pe, routineId: routine.id, isException: true, placeId: routine.placeId);
      event = await events.upsert(base.copyWithJson(patch));
    }

    // the activity of the real interval, linked to the event (so a repeated answer updates it)
    Activity? linked;
    for (final a in await activities.list()) {
      if (a.deletedAt == null && a.eventId == event.id) linked = a;
    }
    if (!w.hasActivity) {
      if (linked != null) await activities.softDelete(linked.id); // the latest answer replaces the earlier one
      return;
    }
    final aTitle = (goal?.title ?? title ?? ctx.title).trim();
    final aDomain = goal?.domain ?? domain;
    final started = atMinute(day, w.activityStart!);
    if (linked != null) {
      await activities.upsert(linked.copyWithJson({
        'goal_id': goal?.id,
        'title': aTitle,
        'domain': aDomain.wire,
        'started_at': _utc(started),
        'duration_min': w.activityDurationMin,
        'status': ActivityStatus.done.wire,
      }));
    } else {
      await activities.upsert(Activity.create(
        goalId: goal?.id,
        title: aTitle,
        domain: aDomain,
        startedAt: started,
        durationMin: w.activityDurationMin!,
        status: ActivityStatus.done,
        eventId: event.id,
      ));
    }
  }

  // ------------------------------------------------------------ prayer

  Future<CalEvent?> _prayerEventOf(FieldContext ctx) async {
    final a = ctx.adhan;
    final e = ctx.legalEnd;
    if (a == null || e == null) return null;
    CalEvent? found;
    for (final ev in await events.list()) {
      if (ev.deletedAt != null || ev.kind != BlockKind.prayer || ev.status == EventStatus.skipped) continue;
      final s = ev.startsAt.toLocal();
      if (!s.isBefore(a) && s.isBefore(e)) {
        found = ev;
        break;
      }
    }
    return found;
  }

  /// The explicit prayer event with the SAME planned start/end as the generated block: it replaces it without moving
  /// anything. Created when missing, updated when it exists.
  Future<CalEvent> _ensurePrayerEvent(FieldContext ctx, Map<String, dynamic> patch) async {
    final existing = await _prayerEventOf(ctx);
    if (existing != null) return events.upsert(existing.copyWithJson(patch));
    final base = CalEvent.create(
      title: ScheduleStrings.generatedPrayerTitle(ctx.prayer ?? ''),
      kind: BlockKind.prayer,
      startsAt: ctx.plannedStart!,
      endsAt: ctx.plannedEnd!,
    );
    return events.upsert(base.copyWithJson(patch));
  }

  /// "هل ذهبتَ؟" answered with a departure time (never before the adhan). [home]: prayed at home = the event with no
  /// actual times, marked done; nothing is measured.
  Future<void> prayerDepart({required FieldContext ctx, DateTime? departAt, bool home = false}) async {
    if (ctx.plannedStart == null || ctx.plannedEnd == null) return;
    if (home) {
      await _ensurePrayerEvent(ctx, {'status': EventStatus.done.wire});
      return;
    }
    var depart = departAt ?? now;
    final adhan = ctx.adhan;
    if (adhan != null && depart.isBefore(adhan)) depart = adhan; // nothing before the adhan (keeps the explicit event inside its legal time)
    await _ensurePrayerEvent(ctx, {'actual_start_at': _utc(depart)});
  }

  /// "هل انتهيتَ؟" = back to the activity. Writes `actual_end_at`; the free time then follows from the real end.
  /// Stores the split measurement in the local log. Returns the split (null when nothing was measured).
  Future<PrayerSplit?> prayerDone({required FieldContext ctx, DateTime? doneAt}) async {
    if (ctx.plannedStart == null || ctx.plannedEnd == null) return null;
    final before = await _prayerEventOf(ctx);
    final depart = before?.actualStartAt?.toLocal();
    var done = doneAt ?? now;
    if (depart != null && done.isBefore(depart)) done = depart;
    await _ensurePrayerEvent(ctx, {'actual_end_at': _utc(done), 'status': EventStatus.done.wire});

    final m = ctx.measure;
    if (depart == null || m == null) return null; // skipped, or prayed at home, or not measurable: nothing is inferred
    final day = ctx.date;
    final split = splitPrayer(depart: minuteOfDay(day, depart), done: minuteOfDay(day, done), walk: m.walkMin, prayer: m.prayerMin, ret: m.returnMin);
    if (split == null) return null;
    await observations?.addTrip(ref: ctx.ref, venue: m.venue, walkMin: split.walkMin, prayerMin: split.prayerMin, returnMin: split.returnMin);
    return split;
  }

  // ------------------------------------------------------------ wake

  /// "هل استيقظتَ؟": a manual sleep log ending at [wakeAt]. Nothing is written when one already ends that day.
  Future<void> wake({required FieldContext ctx, DateTime? wakeAt}) async {
    final end = wakeAt ?? now;
    final iso = toIsoDate(ctx.date);
    for (final l in await sleepLogs.list()) {
      if (l.deletedAt == null && toIsoDate(l.sleepEnd.toLocal()) == iso) return;
    }
    var start = ctx.plannedBedtime;
    if (start == null || !start.isBefore(end)) start = end.subtract(const Duration(minutes: kDefaultSleepMin));
    await sleepLogs.upsert(SleepLog.create(sleepStart: start, sleepEnd: end, source: SleepSource.manual));
  }
}

/// `field_state.skipped` without the entries older than [kSkippedKeepDays] days (or unreadable ones).
Map<String, dynamic> pruneSkipped(Object? raw, DateTime now) {
  final out = <String, dynamic>{};
  if (raw is! Map) return out;
  final limit = now.toUtc().subtract(const Duration(days: kSkippedKeepDays));
  for (final e in raw.entries) {
    final t = e.value is String ? DateTime.tryParse(e.value as String) : null;
    if (t != null && !t.toUtc().isBefore(limit)) out[e.key.toString()] = e.value;
  }
  return out;
}

/// The newest settings row with `field_mode` set (null = nothing to write when it is already so).
UserSettings withFieldMode(Iterable<UserSettings> rows, bool on) =>
    (newestSettings(rows) ?? UserSettings.create()).copyWithJson({'field_mode': on});
