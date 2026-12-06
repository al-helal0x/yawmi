// OWNER: Member 4. Pure logic of trips attached to a routine (rule T) and the duration prefill (rule P).
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import 'engine/resolve_routines.dart' show kOverrideKeys;

const String kLegBefore = 'before';
const String kLegAfter = 'after';
const int kPrefillWindow = 8;

/// Round-half-up mean in integers: `floor((2S+n)/(2n))` (never `round()`).
int _meanHalfUp(List<int> v) {
  final n = v.length;
  final s = v.fold<int>(0, (a, b) => a + b);
  final a = 2 * s + n;
  final b = 2 * n;
  return (a - (a % b)) ~/ b;
}

/// Rule P. values = [duration of the matching commute routine, while the 8-window has room] + the durations of the
/// last 8 recorded trips of the same pair (oldest first). null = nothing to prefill (the user types it).
int? prefillDuration({int? routineMin, required List<int> tripDurationsOldestFirst}) {
  final trips = tripDurationsOldestFirst.length > kPrefillWindow ? tripDurationsOldestFirst.sublist(tripDurationsOldestFirst.length - kPrefillWindow) : tripDurationsOldestFirst;
  final values = <int>[if (routineMin != null && routineMin > 0 && trips.length < kPrefillWindow) routineMin, ...trips.where((d) => d > 0)];
  if (values.isEmpty) return null;
  return _meanHalfUp(values);
}

/// Duration of the commute ROUTINE that matches the pair (same from/to, own duration, not a leg of [exceptId]'s family).
int? matchingRoutineDuration(Iterable<Routine> routines, String? fromId, String? toId, {String? exceptRoutineId}) {
  if (fromId == null || toId == null) return null;
  for (final r in routines) {
    if (r.deletedAt != null || r.kind != BlockKind.commute || r.id == exceptRoutineId) continue;
    if (r.fromPlaceId == fromId && r.toPlaceId == toId && r.durationMin != null && r.durationMin! > 0) return r.durationMin;
  }
  return null;
}

/// Durations of the last 8 recorded trips for the (from, to) pair, oldest first (local `trips` rows only).
List<int> pairTripDurations(Iterable<Trip> trips, String fromId, String toId) {
  final t = [
    for (final x in trips)
      if (x.deletedAt == null && x.fromPlaceId == fromId && x.toPlaceId == toId && x.durationMin != null && x.durationMin! > 0) x,
  ]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  final d = [for (final x in t) x.durationMin!];
  return d.length > kPrefillWindow ? d.sublist(d.length - kPrefillWindow) : d;
}

/// Prefill for a new leg from [fromId] to [toId] (rule P) using the local routines and trips.
int? prefillForPair({required Iterable<Routine> routines, required Iterable<Trip> trips, required String? fromId, required String? toId, String? exceptRoutineId}) {
  if (fromId == null || toId == null) return null;
  return prefillDuration(
    routineMin: matchingRoutineDuration(routines, fromId, toId, exceptRoutineId: exceptRoutineId),
    tripDurationsOldestFirst: pairTripDurations(trips, fromId, toId),
  );
}

bool isLeg(Routine r) => r.anchorRoutineId != null;

/// The (at most one) live leg of [anchorId] on [side].
Routine? legOf(Iterable<Routine> routines, String anchorId, String side) {
  for (final r in routines) {
    if (r.deletedAt == null && r.anchorRoutineId == anchorId && r.anchorSide == side) return r;
  }
  return null;
}

/// Live legs of [anchorId] (before first).
List<Routine> legsOf(Iterable<Routine> routines, String anchorId) {
  final l = [for (final r in routines) if (r.deletedAt == null && r.anchorRoutineId == anchorId) r];
  l.sort((a, b) => (a.anchorSide == kLegBefore ? 0 : 1).compareTo(b.anchorSide == kLegBefore ? 0 : 1));
  return l;
}

/// "رحلة: A ← B"
String legTitle(String fromName, String toName) => 'رحلة: $fromName ← $toName';

/// Only `active` and `duration_min` of a leg's own day override are honoured by the engine; this builds the map
/// from the form's per-weekday switches: [offDays] ("no trip that weekday") and [durationByDay] ("different duration").
Map<String, dynamic> legOverrides({required Set<int> offDays, required Map<int, int> durationByDay}) {
  final out = <String, dynamic>{};
  final days = {...offDays, ...durationByDay.keys}.toList()..sort();
  for (final d in days) {
    out['$d'] = {
      if (durationByDay.containsKey(d)) 'duration_min': durationByDay[d],
      if (offDays.contains(d)) 'active': false,
    };
  }
  return out;
}

/// Reads a leg's overrides back into the form's state (ignores any other key).
({Set<int> off, Map<int, int> duration}) readLegOverrides(Map<String, dynamic> overrides) {
  final off = <int>{};
  final dur = <int, int>{};
  for (final e in overrides.entries) {
    final d = int.tryParse(e.key);
    if (d == null || e.value is! Map) continue;
    final o = e.value as Map;
    if (o['active'] == false) off.add(d);
    if (o['duration_min'] is num) dur[d] = (o['duration_min'] as num).toInt();
  }
  return (off: off, duration: dur);
}

/// Drops override entries of weekdays that are no longer selected on the anchor.
Map<String, dynamic> pruneOverrides(Map<String, dynamic> overrides, Set<int> days) => {
      for (final e in overrides.entries)
        if (days.contains(int.tryParse(e.key))) e.key: e.value,
    };

/// Everything the engine reads for a leg; used to keep the keys honest in tests.
const Set<String> kLegHonouredOverrideKeys = {'active', 'duration_min'};
bool legKeysAreSubsetOfOverrideKeys() => kLegHonouredOverrideKeys.every((k) => k == 'active' || kOverrideKeys.contains(k));
