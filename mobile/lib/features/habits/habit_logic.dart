// OWNER: Member 5 (round L). STUB (contracts/habits.md §3, §5). Keep the signatures; test_vectors/habits.json judges.
import '../../shared/models/models.dart';

class Tally {
  const Tally({this.done = 0, this.expected = 0, this.pct});
  final int done;
  final int expected;
  final int? pct;
}

class HabitDayItem {
  const HabitDayItem({required this.id, required this.done});
  final String id;
  final bool done;
}

class HabitDay {
  const HabitDay({this.items = const [], this.done = 0, this.total = 0, this.pct});
  final List<HabitDayItem> items;
  final int done;
  final int total;
  final int? pct;
}

class TopHabit {
  const TopHabit({required this.id, required this.pct});
  final String id;
  final int pct;
}

class HabitsTally {
  const HabitsTally({this.done = 0, this.expected = 0, this.pct, this.top = const []});
  final int done;
  final int expected;
  final int? pct;
  final List<TopHabit> top;
}

HabitDay habitDayProgress(List<Habit> habits, List<HabitLog> logs, String dateIso, int weekStartIso) => const HabitDay();

Tally habitPeriod(Habit habit, List<HabitLog> logs, String fromIso, String toIso, String todayIso, int weekStartIso) =>
    const Tally();

HabitsTally habitsPeriod(
        List<Habit> habits, List<HabitLog> logs, String fromIso, String toIso, String todayIso, int weekStartIso) =>
    const HabitsTally();

Map<String, int?>? weekdayPattern(
        Habit habit, List<HabitLog> logs, String fromIso, String toIso, String todayIso, int weekStartIso) =>
    null;
