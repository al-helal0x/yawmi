// OWNER: Member 4. Riverpod providers for schedule screens.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/engine_types.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import '../prayer/prayer_providers.dart';
import '../settings/settings_providers.dart';
import 'engine/compute_gaps.dart';
import 'engine/resolve_routines.dart';

final routinesProvider = StreamProvider<List<Routine>>((ref) => repoOf<Routine>().watch());
final eventsProvider = StreamProvider<List<CalEvent>>((ref) => repoOf<CalEvent>().watch());
// Own providers (this module must not depend on the names used by other members).
final scheduleGoalsProvider = StreamProvider<List<Goal>>((ref) => repoOf<Goal>().watch());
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
  const DayPlan({required this.date, required this.prayer, required this.blocks, required this.gaps, required this.commutes, required this.dayStart, required this.dayEnd});
  final DateTime date;
  final PrayerDay prayer;
  final List<ResolvedBlock> blocks;
  final List<Gap> gaps;
  final List<ResolvedBlock> commutes;
  final DateTime dayStart;
  final DateTime dayEnd;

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
  final gaps = computeGaps(blocks, b.start, b.end, settings.safetyMarginPct);
  return DayPlan(date: date, prayer: prayer, blocks: blocks, gaps: gaps, commutes: investableCommutes(blocks), dayStart: b.start, dayEnd: b.end);
});

/// Start of the week containing [d] per the user's `week_start_day`.
DateTime weekStartFor(DateTime d, int weekStartDay) => startOfWeek(d, weekStartDay);

String isoOf(DateTime d) => toIsoDate(d);
