// OWNER: Member 5. Pure trip derivation from place events + route statistics.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../places/geofence_logic.dart';

class PendingLeave {
  const PendingLeave(this.placeId, this.at);
  final String placeId;
  final DateTime at;
}

/// leaving a place then entering a different one = a trip.
class TripBuilder {
  TripBuilder({this.pending, this.maxTrip = const Duration(hours: 6)});
  PendingLeave? pending;
  /// Longer gaps (phone off, overnight…) are not real trips and are dropped.
  final Duration maxTrip;

  Trip? onEvent(PlaceEvent e) {
    if (e.left) {
      pending = PendingLeave(e.placeId, e.at);
      return null;
    }
    final p = pending;
    if (p == null) return null;
    pending = null;
    if (p.placeId == e.placeId) return null; // came back to the same place
    final elapsed = e.at.difference(p.at);
    if (elapsed.isNegative || elapsed > maxTrip) return null;
    final minutes = (elapsed.inSeconds / 60).round();
    return Trip.create(
      fromPlaceId: p.placeId,
      toPlaceId: e.placeId,
      startedAt: p.at.toUtc(),
      endedAt: e.at.toUtc(),
      durationMin: minutes < 1 ? 1 : minutes,
      source: TripSource.auto,
    );
  }
}

class RouteStat {
  const RouteStat({required this.fromId, required this.toId, required this.count, required this.avgMin});
  final String fromId;
  final String toId;
  final int count;
  final int avgMin;
}

/// Average duration per (from → to), most frequent first. Trips without both places/duration are ignored.
List<RouteStat> routeStats(List<Trip> trips) {
  final sums = <String, List<int>>{};
  final ends = <String, (String, String)>{};
  for (final t in trips) {
    if (t.deletedAt != null || t.fromPlaceId == null || t.toPlaceId == null || t.durationMin == null) continue;
    final key = '${t.fromPlaceId}>${t.toPlaceId}';
    (sums[key] ??= []).add(t.durationMin!);
    ends[key] = (t.fromPlaceId!, t.toPlaceId!);
  }
  final out = <RouteStat>[
    for (final e in sums.entries)
      RouteStat(
        fromId: ends[e.key]!.$1,
        toId: ends[e.key]!.$2,
        count: e.value.length,
        avgMin: (e.value.reduce((a, b) => a + b) / e.value.length).round(),
      ),
  ];
  out.sort((a, b) => b.count != a.count ? b.count.compareTo(a.count) : a.fromId.compareTo(b.fromId));
  return out;
}
