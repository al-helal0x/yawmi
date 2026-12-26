// OWNER: Member 4. "خطوات اليوم" (contracts/today_v2.md §2): every block of the day except prayers and travel, with its
// state. Pure Dart.
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';

/// [unrecorded] = the time passed and nothing was written: shown with no mark at all.
enum DayStepStatus { done, now, upcoming, skipped, unrecorded }

class DayStep {
  const DayStep({required this.title, required this.start, required this.end, required this.status});
  final String title;
  final DateTime start;
  final DateTime end;
  final DayStepStatus status;
}

bool _isStep(BlockKind kind) => kind != BlockKind.prayer && kind != BlockKind.commute;

/// [blocks] = the day's plan; [events] = the stored events, needed for "done" and for the skipped steps, which the plan
/// leaves out. Sorted by start.
List<DayStep> daySteps({required DateTime date, required List<ResolvedBlock> blocks, required List<CalEvent> events, required DateTime now}) {
  final iso = toIsoDate(date);
  final dayEvents = [
    for (final e in events)
      if (e.deletedAt == null && toIsoDate(e.startsAt.toLocal()) == iso) e
  ];
  final doneIds = {for (final e in dayEvents) if (e.status == EventStatus.done) e.id};

  DayStepStatus statusOf(ResolvedBlock b) {
    if (b.eventId != null && doneIds.contains(b.eventId)) return DayStepStatus.done;
    if (now.isBefore(b.start)) return DayStepStatus.upcoming;
    if (now.isBefore(b.end)) return DayStepStatus.now;
    return DayStepStatus.unrecorded;
  }

  final steps = <DayStep>[
    for (final b in blocks)
      if (_isStep(b.kind)) DayStep(title: b.title, start: b.start, end: b.end, status: statusOf(b))
  ];

  // one skipped step per routine, and none for a routine the plan still shows
  final seenRoutines = {for (final b in blocks) if (b.routineId != null) b.routineId!};
  for (final e in dayEvents) {
    if (e.status != EventStatus.skipped || !_isStep(e.kind)) continue;
    final routineId = e.routineId;
    if (routineId != null && !seenRoutines.add(routineId)) continue;
    steps.add(DayStep(title: e.title, start: e.startsAt.toLocal(), end: e.endsAt.toLocal(), status: DayStepStatus.skipped));
  }
  steps.sort((a, b) => a.start.compareTo(b.start));
  return steps;
}
