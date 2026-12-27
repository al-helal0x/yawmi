// OWNER: Member 5 (round M). STUB (contracts/routine_insights.md §2). Keep the signatures; test_vectors/round_m.json judges.
import '../../shared/models/models.dart';

class StepRow {
  const StepRow({required this.id, required this.at, required this.state});
  final String id;
  final String at;
  final String state;
}

class RoutineDay {
  const RoutineDay(
      {this.due = false, this.steps = const [], this.current, this.leftMin, this.done = 0, this.total = 0, this.end = '00:00'});
  final bool due;
  final List<StepRow> steps;
  final String? current;
  final int? leftMin;
  final int done;
  final int total;
  final String end;
}

class RoutineWeekDay {
  const RoutineWeekDay({required this.date, required this.done, required this.total});
  final String date;
  final int done;
  final int total;
}

/// [now]: 'HH:MM' on that date, or null.
RoutineDay routineDay(StepList list, List<StepLog> logs, String dateIso, String? now) => const RoutineDay();

List<RoutineWeekDay> routineWeek(StepList list, List<StepLog> logs, String todayIso, int weekStartIso) => const [];
