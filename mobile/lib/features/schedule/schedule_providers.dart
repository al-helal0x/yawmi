// OWNER: Member 4. Riverpod providers for schedule screens.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/engine_types.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import '../prayer/prayer_providers.dart';
import '../settings/settings_providers.dart';
import 'engine/compute_gaps.dart';
import 'engine/ledger.dart';
import 'engine/resolve_routines.dart';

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
  final settings = ref.watch(effectiveSettingsProvider);
  final date = DateTime.parse(iso);
  final blocks = resolveDay(date, routines, events, prayer, settings);
  final b = dayBounds(date, prayer, settings);
  // Phase 3 rules M + A: trip margins are not free time, so free gaps come from the ledger.
  final marginOf = {for (final r in routines) r.id: r.marginMin};
  final ledger = computeLedger(
    blocks,
    b.start,
    b.end,
    tripMarginMin: settings.tripMarginMin,
    safetyMarginPct: settings.safetyMarginPct,
    marginMinOf: (blk) => blk.routineId == null ? null : marginOf[blk.routineId],
  );
  return DayPlan(date: date, prayer: prayer, blocks: blocks, gaps: ledger.gaps, commutes: investableCommutes(blocks), dayStart: b.start, dayEnd: b.end, ledger: ledger);
});

/// Start of the week containing [d] per the user's `week_start_day`.
DateTime weekStartFor(DateTime d, int weekStartDay) => startOfWeek(d, weekStartDay);

String isoOf(DateTime d) => toIsoDate(d);
