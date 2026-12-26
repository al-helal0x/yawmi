// OWNER: Member 4. Logic of the tasks card (any day from today on) and of «ماذا أفعل؟» (contracts/today_v2.md §1, §4, §5). Pure Dart.
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import 'tasks_panel_logic.dart' show toggledStatusPatch;

/// The shortest free time the «ماذا أفعل؟» button is offered for.
const int kMinFreeAskMin = 10;

/// The result of `dayTasks` (§6).
typedef DayTaskLists = ({List<Idea> today, List<Idea> tomorrow, List<Idea> doneToday});

typedef DayTasksFn = DayTaskLists Function(List<Idea> tasks, String todayIso);

/// One choice of «ماذا أفعل؟» (§6 `Option`). [kind] is `task`, `quran`, `goal` or `rest`.
class FreeOption {
  const FreeOption({required this.kind, this.id, required this.title});
  final String kind;
  final String? id;
  final String title;
}

typedef FreeOptionsFn = List<FreeOption> Function({
  required int minutes,
  required List<Idea> today,
  required List<Idea> tomorrow,
  required int quranRemaining,
  required List<Suggestion> gapSuggestions,
});

/// The done rows of `tasksOfDay` (§6): [early] = ticked before the day it is dated.
typedef DayDoneTask = ({Idea task, bool early});

/// The result of `tasksOfDay`, and the rows of the card.
typedef DayRows = ({List<Idea> open, List<DayDoneTask> done});

typedef TasksOfDayFn = DayRows Function(List<Idea> tasks, String dayIso, String todayIso);

/// The rows of the card for [dayIso] (§4). The done ones always come from `tasksOfDay`; today's open ones are
/// `dayTasks().today` (overdue and undated too), a later day's are `tasksOfDay().open`.
DayRows cardRows(List<Idea> tasks, String dayIso, String todayIso, {required DayTasksFn dayTasks, required TasksOfDayFn tasksOfDay}) {
  final ofDay = tasksOfDay(tasks, dayIso, todayIso);
  return (open: dayIso == todayIso ? dayTasks(tasks, todayIso).today : ofDay.open, done: ofDay.done);
}

/// «+ مهمة»: a day other than today goes along as `date`.
String newTaskLocation(String dayIso, String todayIso) => dayIso == todayIso ? '/tasks?new=1' : '/tasks?new=1&date=$dayIso';

/// Tick / un-tick the existing way; [syncReminder] cancels or plans the task's notifications again.
Future<void> toggleDayTask(Repo<Idea> ideas, Idea task, Future<void> Function(Idea) syncReminder) async {
  final saved = await ideas.upsert(task.copyWithJson(toggledStatusPatch(task)));
  await syncReminder(saved);
}

/// Whole minutes left of the free time [now] is in. Null outside the day window, inside a block or a trip margin,
/// and when fewer than [kMinFreeAskMin] minutes are left.
int? freeMinutesNow({
  required DateTime now,
  required List<ResolvedBlock> blocks,
  required DateTime windowStart,
  required DateTime windowEnd,
  required int tripMarginMin,
  int? Function(ResolvedBlock block)? marginMinOf,
}) {
  if (now.isBefore(windowStart) || !now.isBefore(windowEnd)) return null;
  var end = windowEnd;
  for (final b in blocks) {
    var from = b.start;
    var to = b.end;
    if (b.kind == BlockKind.commute) {
      final margin = Duration(minutes: marginMinOf?.call(b) ?? tripMarginMin);
      if (margin > Duration.zero) {
        from = from.subtract(margin);
        to = to.add(margin);
      }
    }
    if (!now.isBefore(to)) continue; // over
    if (!from.isAfter(now)) return null; // running
    if (from.isBefore(end)) end = from;
  }
  final minutes = end.difference(now).inMinutes;
  return minutes < kMinFreeAskMin ? null : minutes;
}
