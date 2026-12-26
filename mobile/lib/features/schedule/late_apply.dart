// OWNER: Member 4. "تأخرت" (contracts/today_v2.md §3): the input of `lateShift`, writing its changes as day exceptions,
// and one undo for all of them. The rule itself is `lateShift` (implemented outside this folder). Pure Dart.
// Only the events table is written, and only by [applyLate]: no routine ever changes.
import '../../shared/engine_types.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import 'engine/prayer_blocks.dart';
import 'field/field_items.dart' show atMinute, minuteOfDay;
import 'now_actions.dart' show TodayUndo;
import 'schedule_strings.dart';

/// The fields of contracts/test_vectors/late_shift.json. Times are minutes of the day; status is `planned` or `done`
/// (skipped blocks are not in the plan).
typedef LateBlock = ({String id, int start, int end, bool fixed, String status});
typedef LateChange = ({String id, int start, int end});
typedef LateResult = ({List<LateChange> changes, List<String> noFit});
typedef LateShiftFn = LateResult Function(List<LateBlock> blocks, int now, int delay);

/// One block of the day with the id it has in [LateBlock] and [LateChange].
typedef LateItem = ({String id, ResolvedBlock block, bool done});

List<LateItem> lateItems(List<ResolvedBlock> blocks, List<CalEvent> events) {
  final doneIds = {for (final e in events) if (e.deletedAt == null && e.status == EventStatus.done) e.id};
  return [
    for (final b in blocks)
      (
        id: b.eventId ?? (b.routineId != null ? 'r:${b.routineId}' : 'p:${b.title}:${b.start.toIso8601String()}'),
        block: b,
        done: b.eventId != null && doneIds.contains(b.eventId),
      )
  ];
}

/// Fixed unless the person says otherwise: prayer, travel, university, course, work, sleep and every one-off event.
bool fixedByDefault(ResolvedBlock b) {
  if (b.eventId != null && b.routineId == null) return true;
  switch (b.kind) {
    case BlockKind.prayer:
    case BlockKind.commute:
    case BlockKind.university:
    case BlockKind.course:
    case BlockKind.work:
    case BlockKind.sleep:
      return true;
    case BlockKind.other:
    case BlockKind.free:
      return false;
  }
}

/// [flipped] = ids whose «ثابت/مرن» the person turned over, for this time only.
List<LateBlock> lateInput(DateTime date, List<LateItem> items, Set<String> flipped) => [
      for (final i in items)
        (
          id: i.id,
          start: minuteOfDay(date, i.block.start),
          end: minuteOfDay(date, i.block.end),
          fixed: fixedByDefault(i.block) != flipped.contains(i.id),
          status: i.done ? 'done' : 'planned',
        )
    ];

/// The rows one «طبّق» wrote; `before` null = the row was added.
class LateUndo implements TodayUndo {
  const LateUndo(this.dateIso, this.rows);
  @override
  final String dateIso;
  final List<({String eventId, CalEvent? before})> rows;

  @override
  String get label => ScheduleStrings.lateApplied;

  /// Added rows are soft-deleted, changed rows get their times back. A row deleted in the meantime stays deleted.
  @override
  Future<void> undo(Repo<CalEvent> events) async {
    final live = {for (final e in await events.list()) e.id: e};
    for (final w in rows) {
      final row = live[w.eventId];
      if (row == null) continue;
      final before = w.before;
      if (before == null) {
        await events.softDelete(row.id);
        continue;
      }
      final old = before.toJson();
      await events.upsert(row.copyWithJson({
        for (final k in const ['starts_at', 'ends_at', 'actual_start_at', 'actual_end_at', 'anchor_prayer', 'anchor_offset_min']) k: old[k],
      }));
    }
  }
}

/// Writes [changes] the way "edit this day" does. Returns null when nothing was written. When a write fails, the ones
/// already made are taken back and the error goes on.
Future<LateUndo?> applyLate({
  required Repo<CalEvent> events,
  required DateTime date,
  required List<LateItem> items,
  required List<LateChange> changes,
}) async {
  final iso = toIsoDate(date);
  final byId = {for (final i in items) i.id: i.block};
  final rows = <({String eventId, CalEvent? before})>[];
  try {
    final live = await events.list();
    for (final c in changes) {
      final block = byId[c.id];
      if (block == null) continue;
      final start = atMinute(date, c.start);
      final end = atMinute(date, c.end);
      CalEvent? row;
      for (final e in live) {
        final same = block.eventId != null
            ? e.id == block.eventId
            : block.routineId != null && e.isException && e.routineId == block.routineId && toIsoDate(e.startsAt.toLocal()) == iso;
        if (same) row = e;
      }
      if (row != null) {
        // the new times are the whole truth for this day: a prayer anchor or a recorded start would override them
        await events.upsert(row.copyWithJson({
          'starts_at': start.toUtc().toIso8601String(),
          'ends_at': end.toUtc().toIso8601String(),
          'actual_start_at': null,
          'actual_end_at': null,
          'anchor_prayer': null,
          'anchor_offset_min': 0,
        }));
        rows.add((eventId: row.id, before: row));
      } else if (block.eventId == null) {
        // a routine block, or a generated prayer the person turned flexible
        final saved = await events.upsert(CalEvent.create(
          title: block.title,
          kind: block is GeneratedPrayerBlock ? BlockKind.prayer : block.kind,
          startsAt: start,
          endsAt: end,
          routineId: block.routineId,
          isException: block.routineId != null,
          placeId: block.placeId,
        ));
        rows.add((eventId: saved.id, before: null));
      }
    }
  } catch (_) {
    await LateUndo(iso, rows).undo(events);
    rethrow;
  }
  return rows.isEmpty ? null : LateUndo(iso, rows);
}
