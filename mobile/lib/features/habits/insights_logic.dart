// OWNER: Member 5 (round M). STUB (contracts/routine_insights.md §3-§5). Keep the signatures; test_vectors/round_m.json judges.
import '../../shared/models/models.dart';

class HabitYear {
  const HabitYear({this.months = const [], this.best, this.span});
  final List<int?> months;
  final int? best;
  final List<int>? span;
}

class ReviewRow {
  const ReviewRow({required this.id, required this.done, required this.expected, required this.pct, this.lowerTo});
  final String id;
  final int done;
  final int expected;
  final int pct;

  /// Only for the weak habit.
  final int? lowerTo;
}

class WeekReview {
  const WeekReview(
      {required this.from, required this.to, this.done = 0, this.expected = 0, this.pct, this.good = const [], this.weak});
  final String from;
  final String to;
  final int done;
  final int expected;
  final int? pct;
  final List<ReviewRow> good;
  final ReviewRow? weak;
}

/// [localDate] is the device-local date of `started_at`.
class StatActivity {
  const StatActivity(
      {required this.localDate, required this.durationMin, required this.domain, this.goalId, required this.status, this.deleted = false});
  final String localDate;
  final int durationMin;
  final String domain;
  final String? goalId;
  final String status;
  final bool deleted;
}

class StatGroup {
  const StatGroup({required this.key, required this.minutes});
  final String key;
  final int minutes;
}

class TopDay {
  const TopDay({required this.date, required this.minutes, required this.group});
  final String date;
  final int minutes;
  final StatGroup group;
}

class WeekStats {
  const WeekStats(
      {required this.from, this.total = 0, this.previous = 0, this.days = const [], this.groups = const [], this.topDay});
  final String from;
  final int total;
  final int previous;
  final List<int> days;
  final List<StatGroup> groups;
  final TopDay? topDay;
}

HabitYear habitsYear(List<Habit> habits, List<HabitLog> logs, int year, String todayIso, int weekStartIso) =>
    const HabitYear();

WeekReview weekReview(List<Habit> habits, List<HabitLog> logs, String todayIso, int weekStartIso) =>
    WeekReview(from: todayIso, to: todayIso);

WeekStats weekStats(List<StatActivity> activities, String dateIso, int weekStartIso) => WeekStats(from: dateIso);
