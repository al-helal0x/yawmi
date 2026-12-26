// OWNER: Member 4. Riverpod providers for schedule screens.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/engine_types.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import '../prayer/prayer_providers.dart';
import '../settings/settings_providers.dart';
import 'day_blocks.dart';
import 'day_tasks.dart';
import 'engine/compute_gaps.dart';
import 'engine/ledger.dart';
import 'engine/resolve_routines.dart';
import 'late_apply.dart';
import 'now_actions.dart';
import 'today_connect.dart';

final routinesProvider = StreamProvider<List<Routine>>((ref) => repoOf<Routine>().watch());
final eventsProvider = StreamProvider<List<CalEvent>>((ref) => repoOf<CalEvent>().watch());
// Own providers (this module must not depend on the names used by other members).
final scheduleGoalsProvider = StreamProvider<List<Goal>>((ref) => repoOf<Goal>().watch());
final schedulePlacesProvider = StreamProvider<List<Place>>((ref) => repoOf<Place>().watch());
final scheduleIdeasProvider = StreamProvider<List<Idea>>((ref) => repoOf<Idea>().watch());
final scheduleTripsProvider = StreamProvider<List<Trip>>((ref) => repoOf<Trip>().watch());
final scheduleActivitiesProvider = StreamProvider<List<Activity>>((ref) => repoOf<Activity>().watch());

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// Day shown on the Today page.
final selectedDateProvider = StateProvider<DateTime>((ref) => _today());

/// Writes of the today screen that can still be taken back, newest last (kept in memory only).
final nowUndoProvider = StateProvider<List<TodayUndo>>((ref) => const <TodayUndo>[]);

/// `lateShift` of contracts/today_v2.md §6 (implemented outside this folder). Null until it is connected here:
/// the «تأخرت» button is then not shown.
final lateShiftProvider = Provider<LateShiftFn?>((ref) => connectedLateShift);

/// `dayProgress` of contracts/today_v2.md §6 (implemented outside this folder). Step statuses are the names of
/// `DayStepStatus`: `done` counts in X, and every step (skipped too) counts in Y.
typedef DayProgressFn = ({int done, int total}) Function(List<String> stepStatuses, List<Idea> tasks, String todayIso);

/// Null until the function is connected here: the "X of Y" line is then not shown.
final dayProgressProvider = Provider<DayProgressFn?>((ref) => connectedDayProgress);

/// `dayTasks` of contracts/today_v2.md §6 (implemented outside this folder). Null until it is connected here:
/// the today page then keeps its earlier tasks panel.
final dayTasksProvider = Provider<DayTasksFn?>((ref) => connectedDayTasks);

/// `tasksOfDay` of §6 (implemented outside this folder): the rows of the day chosen in the tasks card.
final tasksOfDayProvider = Provider<TasksOfDayFn>((ref) => connectedTasksOfDay);

/// `freeOptions` of §6. «ماذا أفعل؟» is shown only when this and [dayTasksProvider] are both connected.
final freeOptionsProvider = Provider<FreeOptionsFn?>((ref) => connectedFreeOptions);

/// Offset (in weeks) of the Week page relative to the current week.
final weekOffsetProvider = StateProvider<int>((ref) => 0);

class DayPlan {
  const DayPlan({required this.date, required this.prayer, required this.blocks, required this.gaps, required this.commutes, required this.dayStart, required this.dayEnd, required this.ledger});
  final DateTime date;
  final PrayerDay prayer;
  final List<ResolvedBlock> blocks;
  final List<Gap> gaps;
  final List<ResolvedBlock> commutes;
  final DateTime dayStart;
  final DateTime dayEnd;

  /// Every minute of the window in exactly one account (kinds + margin + free + crumbs). `gaps` come from it.
  final LedgerResult ledger;

  int get freeUsableMin => totalUsableMinutes(gaps);
  int get commuteMin => commutes.fold(0, (s, b) => s + b.end.difference(b.start).inMinutes);
}

/// Resolved blocks + free gaps of `iso` ('YYYY-MM-DD').
final dayPlanProvider = FutureProvider.family<DayPlan, String>((ref, iso) async {
  final routines = await ref.watch(routinesProvider.future);
  final events = await ref.watch(eventsProvider.future);
  final prayer = await ref.watch(prayerDayProvider(iso).future);
  final settings = settingsForPrayerDay(ref.watch(effectiveSettingsProvider), prayer);
  final date = DateTime.parse(iso);
  final blocks = resolveDay(date, routines, events, prayer, settings);
  final b = dayBounds(date, prayer, settings);
  // Phase 3 rules M + A: trip margins are not free time, so free gaps come from the ledger.
  final ledger = computeLedger(
    blocks,
    b.start,
    b.end,
    tripMarginMin: settings.tripMarginMin,
    safetyMarginPct: settings.safetyMarginPct,
    marginMinOf: routineMarginOf(routines),
  );
  return DayPlan(date: date, prayer: prayer, blocks: blocks, gaps: ledger.gaps, commutes: investableCommutes(blocks), dayStart: b.start, dayEnd: b.end, ledger: ledger);
});

/// Start of the week containing [d] per the user's `week_start_day`.
DateTime weekStartFor(DateTime d, int weekStartDay) => startOfWeek(d, weekStartDay);

String isoOf(DateTime d) => toIsoDate(d);
