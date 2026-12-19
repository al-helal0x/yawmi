// OWNER: Member 5. contracts/phase4_timer_habit.md section 2 (vector habit_counts.json). Pure Dart.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';

/// Half-width of the time window around "now", in minutes (both edges inclusive).
const int kHabitWindowMin = 90;

/// How many days back count: days_ago 0..28 (both inclusive).
const int kHabitDays = 28;

/// The count is capped at this value inside the score.
const int kHabitMaxCount = 5;

/// One activity as the habit count sees it. The platform glue computes [daysAgo] and [startMinute]
/// (local time of the user) from the activity before calling [habitCount].
class HabitItem {
  const HabitItem({required this.daysAgo, required this.startMinute, required this.status, required this.deleted});

  /// Whole local calendar days between the activity's day and today (0 = today, negative = future).
  final int daysAgo;

  /// Minutes since local midnight at which the activity started.
  final int startMinute;

  /// Wire name of the status: `done`, `planned`, `postponed`.
  final String status;
  final bool deleted;
}

/// Number of done, non-deleted items that started within +-[kHabitWindowMin] minutes of [nowMinute]
/// during the last [kHabitDays] days (days_ago 0..28). Future items (negative days_ago) never count.
int habitCount(List<HabitItem> items, int nowMinute) {
  var n = 0;
  for (final it in items) {
    if (it.deleted || it.status != 'done') continue;
    if (it.daysAgo < 0 || it.daysAgo > kHabitDays) continue;
    final diff = it.startMinute - nowMinute;
    if (diff < -kHabitWindowMin || diff > kHabitWindowMin) continue;
    n++;
  }
  return n;
}

/// The item of [a] relative to [now] (both converted to local time): calendar-day difference and local start minute.
HabitItem habitItemOf(Activity a, DateTime now) {
  final s = a.startedAt.toLocal();
  final n = now.toLocal();
  final days = DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(s.year, s.month, s.day)).inDays;
  return HabitItem(
    daysAgo: days,
    startMinute: s.hour * 60 + s.minute,
    status: a.status == ActivityStatus.done ? 'done' : 'other',
    deleted: a.deletedAt != null,
  );
}

/// `habit_count` of one goal at [now]: counts its own activities only.
int habitCountOfGoal(List<Activity> activities, String goalId, DateTime now) {
  final n = now.toLocal();
  final items = <HabitItem>[
    for (final a in activities)
      if (a.goalId == goalId) habitItemOf(a, now),
  ];
  return habitCount(items, n.hour * 60 + n.minute);
}
