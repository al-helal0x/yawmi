// OWNER: Member 4. Phase 4 round E (contracts/phase4_field.md §3, §4, §5, §8). Pure Dart, integers only.
// Port of `pending_questions`, `block_answer`, `split_prayer` and `tasks_for_moment` in tools/phase4_reference.py.
// All times are MINUTES since the local midnight of today (yesterday is negative).

const int kBlockAskWindowMin = 360; // a block question stays this long after the block ends
const int kPrayerAskAfterEndMin = 120;
const int kWakeAskWindowMin = 240;
const int kMissedLimit = 5;
const int kMomentTasksLimit = 5;

/// Routine kinds that are asked "what did you do?" (commute, margin, free, prayer and sleep are not).
const List<String> kAskedBlockKinds = ['university', 'course', 'work', 'other'];

const String kItemBlock = 'block';
const String kItemPrayer = 'prayer';
const String kItemWake = 'wake';

const String kStateOpen = 'open';
const String kStateAnswered = 'answered';
const String kStateNone = 'none';
const String kStateDeparted = 'departed';

const String kQuestionBlock = 'block';
const String kQuestionPrayerDepart = 'prayer_depart';
const String kQuestionPrayerDone = 'prayer_done';
const String kQuestionWake = 'wake';

/// One thing the person could be asked about. Built by the glue (field_items.dart).
class FieldItem {
  const FieldItem._(this.kind, this.ref, this.state, {this.blockKind, this.startMin = 0, this.endMin = 0, this.wakeMin = 0});

  /// A routine occurrence: [state] is `open` or `answered`.
  const FieldItem.block({required String ref, required String blockKind, required int endMin, required String state})
      : this._(kItemBlock, ref, state, blockKind: blockKind, endMin: endMin);

  /// A prayer block: [state] is `none`, `departed` or `answered`.
  const FieldItem.prayer({required String ref, required int startMin, required int endMin, required String state})
      : this._(kItemPrayer, ref, state, startMin: startMin, endMin: endMin);

  /// The planned wake of a day: [state] is `open` or `answered`.
  const FieldItem.wake({required String ref, required int wakeMin, required String state}) : this._(kItemWake, ref, state, wakeMin: wakeMin);

  final String kind;
  final String ref;
  final String state;
  final String? blockKind;
  final int startMin;
  final int endMin;
  final int wakeMin;

  static FieldItem fromJson(Map<String, dynamic> j) {
    final kind = j['kind'] as String;
    final ref = j['ref'] as String;
    final state = j['state'] as String;
    switch (kind) {
      case kItemBlock:
        return FieldItem.block(ref: ref, blockKind: j['block_kind'] as String, endMin: (j['end_min'] as num).toInt(), state: state);
      case kItemPrayer:
        return FieldItem.prayer(ref: ref, startMin: (j['start_min'] as num).toInt(), endMin: (j['end_min'] as num).toInt(), state: state);
      default:
        return FieldItem.wake(ref: ref, wakeMin: (j['wake_min'] as num).toInt(), state: state);
    }
  }
}

class FieldQuestion {
  const FieldQuestion(this.type, this.ref);
  final String type;
  final String ref;
  Map<String, dynamic> toJson() => {'type': type, 'ref': ref};
}

class PendingQuestions {
  const PendingQuestions({required this.now, required this.missed});
  static const PendingQuestions empty = PendingQuestions(now: [], missed: []);

  /// Ordered: the first one is the question the card shows.
  final List<FieldQuestion> now;

  /// Up to 5 newest expired block questions.
  final List<FieldQuestion> missed;

  Map<String, dynamic> toJson() => {
        'now': [for (final q in now) q.toJson()],
        'missed': [for (final q in missed) q.toJson()],
      };
}

int _priority(String type) {
  switch (type) {
    case kQuestionPrayerDone:
      return 0;
    case kQuestionPrayerDepart:
      return 1;
    case kQuestionWake:
      return 2;
    default:
      return 3;
  }
}

class _Asked {
  _Asked(this.type, this.ref, this.anchor);
  final String type;
  final String ref;
  final int anchor;
}

/// Which question the Now-and-next card shows. Field mode off = nothing, ever.
PendingQuestions pendingQuestions({
  required bool fieldMode,
  required Set<String> skipped,
  required int nowMin,
  required List<FieldItem> items,
}) {
  if (!fieldMode) return PendingQuestions.empty;
  final asked = <_Asked>[];
  final missed = <({int end, String ref})>[];
  for (final it in items) {
    if (skipped.contains(it.ref)) continue;
    if (it.kind == kItemBlock) {
      if (it.state != kStateOpen || !kAskedBlockKinds.contains(it.blockKind)) continue;
      if (it.endMin <= nowMin && nowMin < it.endMin + kBlockAskWindowMin) {
        asked.add(_Asked(kQuestionBlock, it.ref, it.endMin));
      } else if (nowMin >= it.endMin + kBlockAskWindowMin) {
        missed.add((end: it.endMin, ref: it.ref));
      }
    } else if (it.kind == kItemPrayer) {
      if (it.state != kStateNone && it.state != kStateDeparted) continue;
      if (it.startMin <= nowMin && nowMin < it.endMin + kPrayerAskAfterEndMin) {
        asked.add(_Asked(it.state == kStateNone ? kQuestionPrayerDepart : kQuestionPrayerDone, it.ref, it.startMin));
      }
    } else if (it.kind == kItemWake) {
      if (it.state != kStateOpen) continue;
      if (it.wakeMin <= nowMin && nowMin < it.wakeMin + kWakeAskWindowMin) asked.add(_Asked(kQuestionWake, it.ref, it.wakeMin));
    }
  }
  asked.sort((a, b) {
    final p = _priority(a.type).compareTo(_priority(b.type));
    if (p != 0) return p;
    final t = b.anchor.compareTo(a.anchor); // newest anchor first
    return t != 0 ? t : a.ref.compareTo(b.ref);
  });
  missed.sort((a, b) {
    final t = b.end.compareTo(a.end);
    return t != 0 ? t : a.ref.compareTo(b.ref);
  });
  return PendingQuestions(
    now: [for (final a in asked) FieldQuestion(a.type, a.ref)],
    missed: [for (final m in missed.take(kMissedLimit)) FieldQuestion(kQuestionBlock, m.ref)],
  );
}

// ---------------------------------------------------------------- "what did you do?"

enum BlockAnswerKind { planned, other, outside }

enum EndChoice {
  now('now'),
  plannedEnd('planned_end'),
  at('at');

  const EndChoice(this.wire);
  final String wire;
}

/// What an answer writes. Event: [eventStatus] `done` (with the actual times) or `skipped` (no actual times).
/// Activity: only for other / outside, and only when the interval is not empty.
class BlockAnswerWrite {
  const BlockAnswerWrite({required this.eventStatus, this.actualStart, this.actualEnd, this.activityStart, this.activityDurationMin});
  final String eventStatus;
  final int? actualStart;
  final int? actualEnd;
  final int? activityStart;
  final int? activityDurationMin;

  bool get hasActivity => activityStart != null;

  Map<String, dynamic> toJson() => {
        'event': {'status': eventStatus, 'actual_start': actualStart, 'actual_end': actualEnd},
        'activity': hasActivity ? {'start': activityStart, 'duration_min': activityDurationMin} : null,
      };
}

/// `at` end choice needs [atEnd]; [atStart] overrides the planned start.
BlockAnswerWrite blockAnswer({
  required BlockAnswerKind answer,
  required int plannedStart,
  required int plannedEnd,
  required int now,
  EndChoice endChoice = EndChoice.plannedEnd,
  int? atEnd,
  int? atStart,
}) {
  final start = atStart ?? plannedStart;
  final int end;
  switch (endChoice) {
    case EndChoice.now:
      end = now;
      break;
    case EndChoice.plannedEnd:
      end = plannedEnd;
      break;
    case EndChoice.at:
      end = atEnd ?? plannedEnd;
      break;
  }
  if (answer == BlockAnswerKind.planned) {
    return BlockAnswerWrite(eventStatus: 'done', actualStart: start, actualEnd: end);
  }
  final dur = end - start;
  return BlockAnswerWrite(eventStatus: 'skipped', activityStart: dur > 0 ? start : null, activityDurationMin: dur > 0 ? dur : null);
}

// ---------------------------------------------------------------- the prayer measurement

class PrayerSplit {
  const PrayerSplit({required this.walkMin, required this.prayerMin, required this.returnMin});
  final int walkMin;
  final int prayerMin;
  final int returnMin;
  Map<String, dynamic> toJson() => {'walk_min': walkMin, 'prayer_min': prayerMin, 'return_min': returnMin};
}

/// The time away (depart..done) split by the CURRENT walk / prayer / return minutes used as weights: integers, half up;
/// the return is the remainder (never negative). Null (nothing is measured) when the total or the weights are not positive.
PrayerSplit? splitPrayer({required int depart, required int done, required int walk, required int prayer, required int ret}) {
  final t = done - depart;
  final s = walk + prayer + ret;
  if (t <= 0 || s <= 0) return null;
  var w = (2 * t * walk + s) ~/ (2 * s);
  var p = (2 * t * prayer + s) ~/ (2 * s);
  var r = t - w - p;
  if (r < 0) {
    p += r;
    r = 0;
    if (p < 0) {
      w += p;
      p = 0;
    }
  }
  return PrayerSplit(walkMin: w, prayerMin: p, returnMin: r);
}

// ---------------------------------------------------------------- tasks of this moment

class MomentTask {
  const MomentTask({required this.id, this.prayer, this.priority = 0, this.group});
  final String id;
  final String? prayer;
  final int priority;
  final String? group;

  static MomentTask fromJson(Map<String, dynamic> j) =>
      MomentTask(id: j['id'] as String, prayer: j['prayer'] as String?, priority: (j['priority'] as num).toInt(), group: j['group'] as String?);
}

class MomentTasks {
  const MomentTasks({required this.ids, required this.more});
  final List<String> ids;
  final int more;
  Map<String, dynamic> toJson() => {'ids': ids, 'more': more};
}

/// [tasks]: the OPEN tasks with `remind_date` = today (filtered by the glue). A task tied to a prayer shows from the END of
/// that prayer's block ([prayerEnd], a minute of today) until the day ends. Order: priority desc, then group (no group
/// last), then id. At most 5; `more` counts the rest.
MomentTasks tasksForMoment({required int nowMin, required Map<String, int> prayerEnd, required List<MomentTask> tasks}) {
  final shown = [
    for (final t in tasks)
      if (t.prayer != null && prayerEnd.containsKey(t.prayer) && prayerEnd[t.prayer]! <= nowMin) t
  ]..sort((a, b) {
      final p = b.priority.compareTo(a.priority);
      if (p != 0) return p;
      final ag = a.group == null, bg = b.group == null;
      if (ag != bg) return ag ? 1 : -1; // no group last
      final g = (a.group ?? '').compareTo(b.group ?? '');
      return g != 0 ? g : a.id.compareTo(b.id);
    });
  final n = shown.length;
  return MomentTasks(ids: [for (final t in shown.take(kMomentTasksLimit)) t.id], more: n > kMomentTasksLimit ? n - kMomentTasksLimit : 0);
}

// ---------------------------------------------------------------- the inline time stepper

/// A time chosen with the +/- buttons of the card (no dialog): [value] moved by [delta] minutes, kept inside [lo]..[hi].
int stepMinute(int value, int delta, int lo, int hi) {
  final v = value + delta;
  if (hi < lo) return lo;
  return v < lo ? lo : (v > hi ? hi : v);
}

/// 'HH:MM' of a minute since midnight (negative = yesterday, past 24:00 = after midnight).
String minuteLabel(int minute) {
  var m = minute % 1440;
  if (m < 0) m += 1440;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}
