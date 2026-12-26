// OWNER: Member 4. "تم" / "تخطَّ" of the now card and their undo (contracts/today_v2.md §1). Pure Dart over the repository.
// Only the events table is written: no routine ever changes.
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import 'engine/prayer_blocks.dart';
import 'routine_logic.dart' show buildOccurrenceEvent;
import 'schedule_strings.dart';

/// The stored block running at [now]: the earliest start wins (ties keep the plan's order), like rule N.
/// Null in a gap, outside the day window, and during a generated prayer (nothing is stored for it).
ResolvedBlock? currentActionBlock(List<ResolvedBlock> blocks, DateTime now, {required DateTime windowStart, required DateTime windowEnd}) {
  if (now.isBefore(windowStart) || !now.isBefore(windowEnd)) return null;
  ResolvedBlock? found;
  for (final b in blocks) {
    if (b is GeneratedPrayerBlock) continue;
    if (now.isBefore(b.start) || !now.isBefore(b.end)) continue;
    if (found == null || b.start.isBefore(found.start)) found = b;
  }
  return found;
}

/// Something written from the today screen that «تراجع» can take back.
abstract class TodayUndo {
  String get dateIso;

  /// The line shown next to «تراجع».
  String get label;
  Future<void> undo(Repo<CalEvent> events);
}

/// What one tap wrote, enough to take it back.
class NowUndo implements TodayUndo {
  const NowUndo({required this.dateIso, required this.title, required this.skipped, required this.eventId, this.before});
  @override
  final String dateIso;
  final String title;

  /// true = "تخطَّ", false = "تم".
  final bool skipped;

  /// The row that was written.
  final String eventId;

  /// The row as it was before; null = the row was added by the tap.
  final CalEvent? before;

  @override
  String get label => skipped ? ScheduleStrings.nowSkippedSaved(title) : ScheduleStrings.nowDoneSaved(title);

  @override
  Future<void> undo(Repo<CalEvent> events) => undoNowAction(events, this);
}

/// The stored row behind [block]: its event, or the exception this routine already has on [date].
Future<CalEvent?> _rowOf(Repo<CalEvent> events, ResolvedBlock block, DateTime date) async {
  final iso = toIsoDate(date);
  CalEvent? found;
  for (final e in await events.list()) {
    final same = block.eventId != null
        ? e.id == block.eventId
        : e.isException && e.routineId == block.routineId && toIsoDate(e.startsAt.toLocal()) == iso;
    if (same) found = e;
  }
  return found;
}

/// "تم" (the existing "finished now"). A routine block gets its occurrence event; an event is marked done and ends
/// [now]. Returns null when nothing was written (already done, row gone, or a trip leg, which follows its routine).
Future<NowUndo?> finishBlock({
  required Repo<CalEvent> events,
  required ResolvedBlock block,
  required Routine? routine,
  required DateTime date,
  required PrayerDay prayer,
  required DateTime now,
}) async {
  final row = await _rowOf(events, block, date);
  if (row == null) {
    if (block.eventId != null || routine == null) return null;
    final occurrence = buildOccurrenceEvent(routine: routine, date: date, prayer: prayer, actualStart: block.start, actualEnd: now);
    if (occurrence == null) return null;
    final saved = await events.upsert(occurrence);
    return NowUndo(dateIso: toIsoDate(date), title: block.title, skipped: false, eventId: saved.id);
  }
  if (row.status == EventStatus.done && row.actualEndAt != null) return null;
  await events.upsert(row.copyWithJson({'status': EventStatus.done.wire, 'actual_end_at': now.toUtc().toIso8601String()}));
  return NowUndo(dateIso: toIsoDate(date), title: block.title, skipped: false, eventId: row.id, before: row);
}

/// "تخطَّ" (the existing "cancel this day"): a skipped exception for a routine block, status skipped for an event.
/// Returns null when nothing was written.
Future<NowUndo?> skipBlock({required Repo<CalEvent> events, required ResolvedBlock block, required DateTime date}) async {
  final row = await _rowOf(events, block, date);
  if (row == null) {
    if (block.eventId != null || block.routineId == null) return null;
    final saved = await events.upsert(CalEvent.create(
      title: block.title,
      kind: block.kind,
      startsAt: block.start,
      endsAt: block.end,
      status: EventStatus.skipped,
      routineId: block.routineId,
      isException: true,
    ));
    return NowUndo(dateIso: toIsoDate(date), title: block.title, skipped: true, eventId: saved.id);
  }
  if (row.status == EventStatus.skipped) return null;
  await events.upsert(row.copyWithJson({'status': EventStatus.skipped.wire}));
  return NowUndo(dateIso: toIsoDate(date), title: block.title, skipped: true, eventId: row.id, before: row);
}

/// An added row is soft-deleted; a changed row gets its previous values back (only the fields the tap changed).
/// A row deleted in the meantime stays deleted.
Future<void> undoNowAction(Repo<CalEvent> events, NowUndo undo) async {
  CalEvent? row;
  for (final e in await events.list()) {
    if (e.id == undo.eventId) row = e;
  }
  if (row == null) return;
  final before = undo.before;
  if (before == null) {
    await events.softDelete(row.id);
    return;
  }
  await events.upsert(row.copyWithJson({
    'status': before.status.wire,
    'actual_end_at': before.actualEndAt?.toUtc().toIso8601String(),
  }));
}
