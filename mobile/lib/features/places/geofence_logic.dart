// OWNER: Member 5. Pure geofence maths + state machine (no plugins) so it is unit-testable.
import 'dart:math' as math;
import '../../shared/models/models.dart';

enum PlaceEventKind { entered, left }

class PlaceEvent {
  const PlaceEvent({required this.placeId, required this.kind, required this.at});
  final String placeId;
  final PlaceEventKind kind;
  final DateTime at;
  bool get entered => kind == PlaceEventKind.entered;
  bool get left => kind == PlaceEventKind.left;
  @override
  String toString() => 'PlaceEvent($placeId, ${kind.name}, $at)';
}

/// Great-circle distance in metres.
double distanceMeters(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1.0, math.sqrt(a)));
}

class TrackerResult {
  const TrackerResult(this.events, {this.unknownPlaceAt});
  final List<PlaceEvent> events;
  /// Set once when the user has stayed > dwell at a spot that is not any known place: (lat, lon).
  final ({double lat, double lon})? unknownPlaceAt;
}

class GeofenceTracker {
  GeofenceTracker({
    this.exitMarginM = 30,
    this.dwell = const Duration(minutes: 20),
    this.anchorRadiusM = 100,
    Set<String>? initialInside,
  }) : _inside = {...?initialInside};

  /// Extra metres beyond the radius before we consider the user to have left (avoids GPS flapping).
  final double exitMarginM;
  final Duration dwell;
  final double anchorRadiusM;

  final Set<String> _inside;
  double? _anchorLat;
  double? _anchorLon;
  DateTime? _anchorAt;
  bool _asked = false;

  Set<String> get inside => Set.unmodifiable(_inside);

  TrackerResult update({
    required double lat,
    required double lon,
    required List<Place> places,
    required DateTime now,
  }) {
    final live = places.where((p) => p.deletedAt == null).toList();
    final ids = live.map((p) => p.id).toSet();
    _inside.removeWhere((id) => !ids.contains(id)); // deleted places: drop silently

    final left = <PlaceEvent>[];
    final entered = <PlaceEvent>[];
    for (final p in live) {
      final d = distanceMeters(lat, lon, p.latitude, p.longitude);
      final wasInside = _inside.contains(p.id);
      if (!wasInside && d <= p.radiusM) {
        _inside.add(p.id);
        entered.add(PlaceEvent(placeId: p.id, kind: PlaceEventKind.entered, at: now));
      } else if (wasInside && d > p.radiusM + exitMarginM) {
        _inside.remove(p.id);
        left.add(PlaceEvent(placeId: p.id, kind: PlaceEventKind.left, at: now));
      }
    }

    ({double lat, double lon})? unknown;
    if (_inside.isNotEmpty) {
      _anchorLat = _anchorLon = _anchorAt = null;
      _asked = false;
    } else {
      final moved = _anchorLat == null || distanceMeters(_anchorLat!, _anchorLon!, lat, lon) > anchorRadiusM;
      if (moved) {
        _anchorLat = lat;
        _anchorLon = lon;
        _anchorAt = now;
        _asked = false;
      } else if (!_asked && now.difference(_anchorAt!) >= dwell) {
        _asked = true;
        unknown = (lat: _anchorLat!, lon: _anchorLon!);
      }
    }
    return TrackerResult([...left, ...entered], unknownPlaceAt: unknown);
  }
}
