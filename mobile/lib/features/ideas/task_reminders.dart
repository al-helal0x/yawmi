// OWNER: Member 5. Notification instants of a task, group names (contracts/phase4_field.md section 8,
// vector task_reminders.json). Plain Dart, integers only, no plugin imports (unit-testable).
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import 'task_logic.dart' show isOpenTask, todayIsoOf;

/// Minute of the day (local) used when a task has only a date: 09:00.
const int kDefaultAllDayReminderMin = 540;

/// Valid lead times: 1..43200 minutes, at most 5 per task.
const int kBeforeMin = 1;
const int kBeforeMax = 43200;
const int kBeforeCount = 5;

/// A group name is at most 60 characters.
const int kGroupMaxChars = 60;

const String kMomentAt = 'at';
const String kMomentPrayer = 'prayer';
const String kMomentDate = 'date';

/// One notification of a task: [at] (local wall clock) and its lead time ([beforeMin] = 0 is the due moment itself).
class ReminderInstant {
  const ReminderInstant(this.at, this.beforeMin);
  final DateTime at;
  final int beforeMin;
}

/// Lead times cleaned up: only 1..43200, no duplicates, the 5 largest, ascending.
List<int> sanitizeBefore(List<int> raw) {
  final unique = <int>{};
  for (final r in raw) {
    if (r >= kBeforeMin && r <= kBeforeMax) unique.add(r);
  }
  final largestFirst = unique.toList()..sort((a, b) => b.compareTo(a));
  final top = largestFirst.take(kBeforeCount).toList()..sort();
  return top;
}

/// Group name cleanup: trimmed, runs of white space collapsed to one space, cut at 60 characters;
/// null when nothing is left.
String? normalizeGroup(String? group) {
  if (group == null) return null;
  var s = group.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (s.isEmpty) return null;
  if (s.runes.length > kGroupMaxChars) s = String.fromCharCodes(s.runes.take(kGroupMaxChars));
  s = s.trim();
  return s.isEmpty ? null : s;
}

DateTime? _dayOf(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// The notification instants of a task, ascending, only those STRICTLY after "now" ([nowDate] + [nowMin]).
/// [kind]: `at` (exact time, [minute] = its local minute of the day), `prayer` ([minute] = the prayer's local minute
/// of [date], plus [offsetMin], which may be negative) or `date` (only a date: 09:00).
/// The due moment is always an instant with beforeMin 0; every sanitized lead time adds one earlier instant.
List<ReminderInstant> reminderInstants({
  required String kind,
  required String date,
  required int minute,
  int offsetMin = 0,
  List<int> beforeMin = const [],
  required String nowDate,
  required int nowMin,
}) {
  final day = _dayOf(date);
  final nowDay = _dayOf(nowDate);
  if (day == null || nowDay == null) return const [];
  final int due;
  if (kind == kMomentDate) {
    due = kDefaultAllDayReminderMin;
  } else if (kind == kMomentPrayer) {
    due = minute + offsetMin;
  } else {
    due = minute;
  }
  final now = DateTime(nowDay.year, nowDay.month, nowDay.day, 0, nowMin);
  final leads = <int>[0, ...sanitizeBefore(beforeMin)];
  final out = <ReminderInstant>[];
  for (final b in leads) {
    // wall-clock arithmetic: minutes outside 0..1439 roll over the day (a lead time across midnight)
    final at = DateTime(day.year, day.month, day.day, 0, due - b);
    if (at.isAfter(now)) out.add(ReminderInstant(at, b));
  }
  out.sort((a, b) {
    final c = a.at.compareTo(b.at);
    return c != 0 ? c : b.beforeMin.compareTo(a.beforeMin);
  });
  return out;
}

// ----------------------------------------------------------------------------- from an Idea

/// `at`, `prayer` or `date` for the moment of [i]; null when the task has none.
/// An exact time wins over a prayer anchor, which wins over a bare date.
String? momentKindOf(Idea i) {
  if (i.remindAt != null) return kMomentAt;
  if (i.remindPrayer != null && i.remindDate != null) return kMomentPrayer;
  if (i.remindDate != null) return kMomentDate;
  return null;
}

/// Notification id of one instant of a task: `<idea id>:r<before_min>`.
String taskNotifId(String ideaId, int beforeMin) => '$ideaId:r$beforeMin';

class PlannedTaskReminder {
  const PlannedTaskReminder({required this.id, required this.at, required this.beforeMin});
  final String id;
  final DateTime at;
  final int beforeMin;
}

/// The notifications an open task needs now. Empty for a closed task (done / archived / deleted) or a task without a
/// moment. [prayerMinute] is the local minute of the task's prayer on its date (null = unknown: no instants).
List<PlannedTaskReminder> planTaskReminders(Idea i, {required int? prayerMinute, required DateTime now}) {
  if (!isOpenTask(i)) return const [];
  final kind = momentKindOf(i);
  if (kind == null) return const [];
  String date;
  int minute = 0;
  if (kind == kMomentAt) {
    final l = i.remindAt!.toLocal();
    date = todayIsoOf(l);
    minute = l.hour * 60 + l.minute;
  } else if (kind == kMomentPrayer) {
    if (prayerMinute == null) return const [];
    date = i.remindDate!;
    minute = prayerMinute;
  } else {
    date = i.remindDate!;
  }
  final instants = reminderInstants(
    kind: kind,
    date: date,
    minute: minute,
    offsetMin: kind == kMomentPrayer ? i.remindOffsetMin : 0,
    beforeMin: i.remindBeforeMin,
    nowDate: todayIsoOf(now),
    nowMin: now.hour * 60 + now.minute,
  );
  return [for (final x in instants) PlannedTaskReminder(id: taskNotifId(i.id, x.beforeMin), at: x.at, beforeMin: x.beforeMin)];
}

/// Local minute of the day of an "HH:MM" clock; null when malformed.
int? clockMinute(String hhmm) {
  final p = hhmm.split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
  return h * 60 + m;
}

/// Whether the prayer is needed to compute the instants of [i].
bool needsPrayerTimes(Idea i) => momentKindOf(i) == kMomentPrayer;

PrayerName? prayerOfMoment(Idea i) => needsPrayerTimes(i) ? i.remindPrayer : null;
