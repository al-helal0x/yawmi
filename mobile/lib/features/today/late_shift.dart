// OWNER: Member 5. «تأخرت» (contracts/today_v2.md §3, §6). Pure Dart: no clock, no database.
// Port of `late_shift` in tools/late_reference.py. Vectors: contracts/test_vectors/late_shift.json.
import '../../shared/enums.dart';

/// A flexible block left with fewer minutes than this is not changed.
const int kLateMinLen = 10;

const int _dayEnd = 24 * 60;

/// One block of the day. [start] and [end] are minutes of the day.
class LateBlock {
  const LateBlock({required this.id, required this.start, required this.end, required this.fixed, required this.status});
  final String id;
  final int start;
  final int end;
  final bool fixed;
  final EventStatus status;
}

/// The new times of a block that moved or got shorter.
class LateChange {
  const LateChange({required this.id, required this.start, required this.end});
  final String id;
  final int start;
  final int end;
}

class LateShiftResult {
  const LateShiftResult({required this.changes, required this.noFit});
  final List<LateChange> changes;

  /// Ids of flexible blocks with no room left; they stay as they are.
  final List<String> noFit;
}

/// The default «ثابت / مرن» of a block. The preview may flip it for one time.
bool isFixedByDefault({required BlockKind kind, required bool isOneOffEvent}) {
  if (isOneOffEvent) return true;
  switch (kind) {
    case BlockKind.prayer:
    case BlockKind.commute:
    case BlockKind.university:
    case BlockKind.course:
    case BlockKind.work:
    case BlockKind.sleep:
      return true;
    case BlockKind.free:
    case BlockKind.other:
      return false;
  }
}

/// Delays the first current or upcoming flexible block by [delay] minutes. Later
/// flexible blocks start at max(own start, end of what precedes), and none passes
/// the start of the next fixed block. Only `planned` blocks ending after [now] count.
LateShiftResult lateShift(List<LateBlock> blocks, int now, int delay) {
  final live = blocks.where((b) => b.status == EventStatus.planned && b.end > now).toList();
  live.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    return byStart != 0 ? byStart : a.id.compareTo(b.id);
  });
  // Already in start order, because [live] is sorted.
  final walls = [
    for (final b in live)
      if (b.fixed) b.start,
  ];

  final changes = <LateChange>[];
  final noFit = <String>[];
  var cursor = 0;
  var first = true;
  for (final b in live) {
    if (b.fixed) {
      if (b.end > cursor) cursor = b.end;
      continue;
    }
    var start = first ? b.start + delay : b.start;
    if (cursor > start) start = cursor;
    first = false;
    var end = start + (b.end - b.start);
    final wall = walls.firstWhere((w) => w >= b.start, orElse: () => _dayEnd);
    if (wall < end) end = wall;
    if (end - start < kLateMinLen) {
      noFit.add(b.id);
      continue;
    }
    if (start != b.start || end != b.end) changes.add(LateChange(id: b.id, start: start, end: end));
    cursor = end;
  }
  return LateShiftResult(changes: changes, noFit: noFit);
}
