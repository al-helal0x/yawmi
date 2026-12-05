// OWNER: Member 5. Rule P (contracts/phase3_routines.md §3): the duration prefilled when adding a trip from A to B.
// Pure Dart (no Flutter imports) so it is unit-tested.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';

/// Window of observations (same as the learning rule L).
const int kPrefillWindow = 8;

class TripPrefill {
  const TripPrefill({required this.minutes, required this.fromRoutine, required this.tripCount});
  final int minutes;
  /// The matching commute routine's duration is one of the observations.
  final bool fromRoutine;
  /// How many recorded `trips` (A→B) were averaged.
  final int tripCount;
}

int _hm(String s) {
  final p = s.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

/// Duration of a commute routine in minutes: `duration` mode, or fixed start/end times. null when not computable
/// (prayer-relative times need that day's prayer times, so they are not used as a known duration).
int? routineDurationMin(Routine r) {
  if (r.endMode == EndMode.duration) {
    final d = r.durationMin;
    return (d != null && d > 0) ? d : null;
  }
  if (r.endMode == EndMode.fixed && r.startMode == StartMode.fixed && r.startTime != null && r.endTime != null) {
    try {
      final d = _hm(r.endTime!) - _hm(r.startTime!);
      return d > 0 ? d : null;
    } on FormatException {
      return null;
    } on RangeError {
      return null;
    }
  }
  return null;
}

/// floor((2*S + n) / (2*n)) — integer-exact "round half up" (never banker's rounding or away-from-zero).
int roundHalfUpMean(int sum, int n) {
  final num2 = 2 * sum + n;
  final den = 2 * n;
  var q = num2 ~/ den;
  if (num2 % den != 0 && (num2 < 0) != (den < 0)) q -= 1; // floor for negatives (not needed for durations, kept exact)
  return q;
}

/// values = [duration of the matching commute routine, only while the window has room] + the durations of the last 8
/// recorded `trips` of the pair (oldest first). prefill = floor((2S+n)/(2n)). No routine and no trips: null.
TripPrefill? tripPrefill({
  required String? fromId,
  required String? toId,
  required List<Routine> routines,
  required List<Trip> trips,
}) {
  if (fromId == null || toId == null || fromId == toId) return null;

  final pair = trips
      .where((t) => t.deletedAt == null && t.fromPlaceId == fromId && t.toPlaceId == toId && t.durationMin != null && t.durationMin! > 0)
      .toList()
    ..sort((a, b) {
      final c = a.startedAt.compareTo(b.startedAt);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
  final recent = pair.length > kPrefillWindow ? pair.sublist(pair.length - kPrefillWindow) : pair;

  final matching = routines
      .where((r) => r.deletedAt == null && r.active && r.kind == BlockKind.commute && r.fromPlaceId == fromId && r.toPlaceId == toId)
      .toList()
    ..sort((a, b) {
      final c = a.sortOrder.compareTo(b.sortOrder);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
  int? routineMin;
  for (final r in matching) {
    routineMin = routineDurationMin(r);
    if (routineMin != null) break;
  }

  final useRoutine = routineMin != null && recent.length < kPrefillWindow; // the plan counts while there is room
  final values = <int>[if (useRoutine) routineMin, for (final t in recent) t.durationMin!];
  if (values.isEmpty) return null;
  final sum = values.fold<int>(0, (s, v) => s + v);
  return TripPrefill(minutes: roundHalfUpMean(sum, values.length), fromRoutine: useRoutine, tripCount: recent.length);
}
