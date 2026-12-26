// Manager (round I merge): adapts the pure functions of features/today to the types of the schedule screens.
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../today/day_progress.dart' as logic;
import '../today/day_tasks.dart' as logic;
import '../today/free_options.dart' as logic;
import '../today/late_shift.dart' as logic;
import '../today/tasks_of_day.dart' as logic;
import 'day_tasks.dart';
import 'late_apply.dart';

LateResult connectedLateShift(List<LateBlock> blocks, int now, int delay) {
  final r = logic.lateShift([
    for (final b in blocks)
      logic.LateBlock(id: b.id, start: b.start, end: b.end, fixed: b.fixed, status: b.status == 'done' ? EventStatus.done : EventStatus.planned),
  ], now, delay);
  return (changes: [for (final c in r.changes) (id: c.id, start: c.start, end: c.end)], noFit: r.noFit);
}

({int done, int total}) connectedDayProgress(List<String> stepStatuses, List<Idea> tasks, String todayIso) {
  final r = logic.dayProgress([
    for (final s in stepStatuses) logic.DayStep(status: s == 'done' ? EventStatus.done : EventStatus.planned),
  ], tasks, todayIso);
  return (done: r.done, total: r.total);
}

DayTaskLists connectedDayTasks(List<Idea> tasks, String todayIso) {
  final r = logic.dayTasks(tasks, todayIso);
  return (today: r.today, tomorrow: r.tomorrow, doneToday: r.doneToday);
}

DayRows connectedTasksOfDay(List<Idea> tasks, String dayIso, String todayIso) {
  final r = logic.tasksOfDay(tasks, dayIso, todayIso);
  return (open: r.open, done: [for (final d in r.done) (task: d.task, early: d.early)]);
}

List<FreeOption> connectedFreeOptions({
  required int minutes,
  required List<Idea> today,
  required List<Idea> tomorrow,
  required int quranRemaining,
  required List<Suggestion> gapSuggestions,
}) =>
    [
      for (final o in logic.freeOptions(minutes: minutes, today: today, tomorrow: tomorrow, quranRemaining: quranRemaining, gapSuggestions: gapSuggestions))
        FreeOption(kind: o.kind.name, id: o.id, title: o.title),
    ];
