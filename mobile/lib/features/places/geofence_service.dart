// OWNER: Member 5. Low-power place monitoring (geolocator). Emits PlaceEvent on `placeEvents`.
// init* never throws and never prompts for permission at startup: if location is not already granted
// it simply stays idle; the places page calls startGeofences(requestPermission: true) after the user acts.
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/notifications/notification_service.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'geofence_logic.dart';
import 'places_strings.dart';

export 'geofence_logic.dart' show PlaceEvent, PlaceEventKind;

/// Automatic trip tracking switch (off by default). Place monitoring only runs while it is on.
const String kPrefsTrackingEnabled = 'tracking_enabled';
const String kPrefsGeofenceInside = 'geofence_inside';
const String kPrefsUnknownPlace = 'pending_unknown_place'; // "lat,lon"

enum LocationAccess { granted, denied, deniedForever, serviceOff, unsupported }

final StreamController<PlaceEvent> _events = StreamController<PlaceEvent>.broadcast();

/// Enter/leave events for the user's places.
Stream<PlaceEvent> get placeEvents => _events.stream;

final GeofenceTracker _tracker = GeofenceTracker();
StreamSubscription<Position>? _posSub;
StreamSubscription<List<Place>>? _placesSub;
List<Place> _places = const [];

bool get _platformSupported =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

Future<bool> _trackingEnabled() async {
  try {
    return (await SharedPreferences.getInstance()).getBool(kPrefsTrackingEnabled) ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> initGeofences() async {
  try {
    _placesSub ??= repoOf<Place>().watch().listen((p) => _places = p, onError: (_) {});
    // Background location costs battery: it starts only after the user enabled trip tracking (never silently).
    if (await _trackingEnabled()) await startGeofences();
  } catch (_) {
    // Demo mode / emulator / denied permission: geofencing is optional.
  }
}

/// Checks (and optionally requests) location permission.
Future<LocationAccess> ensureLocationAccess({bool request = false}) async {
  if (!_platformSupported) return LocationAccess.unsupported;
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceOff;
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied && request) p = await Geolocator.requestPermission();
    switch (p) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return LocationAccess.granted;
      case LocationPermission.deniedForever:
        return LocationAccess.deniedForever;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return LocationAccess.denied;
    }
  } catch (_) {
    return LocationAccess.unsupported;
  }
}

String locationAccessMessage(LocationAccess a) {
  switch (a) {
    case LocationAccess.granted:
      return '';
    case LocationAccess.denied:
      return PlacesStrings.denied;
    case LocationAccess.deniedForever:
      return PlacesStrings.deniedForever;
    case LocationAccess.serviceOff:
      return PlacesStrings.serviceOff;
    case LocationAccess.unsupported:
      return PlacesStrings.unsupported;
  }
}

/// (Re)starts the low-accuracy position stream. Safe to call repeatedly.
Future<LocationAccess> startGeofences({bool requestPermission = false}) async {
  try {
    await _posSub?.cancel();
    _posSub = null;
    final access = await ensureLocationAccess(request: requestPermission);
    if (access != LocationAccess.granted) return access;
    _posSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, distanceFilter: 100),
    ).listen((pos) => _onPosition(pos.latitude, pos.longitude), onError: (_) {});
    return access;
  } catch (_) {
    return LocationAccess.unsupported;
  }
}

Future<void> stopGeofences() async {
  await _posSub?.cancel();
  _posSub = null;
}

/// One-shot current position (null on failure/timeout).
Future<Position?> currentPosition({LocationAccuracy accuracy = LocationAccuracy.high}) async {
  try {
    return await Geolocator.getPositionStream(locationSettings: LocationSettings(accuracy: accuracy))
        .first
        .timeout(const Duration(seconds: 20));
  } catch (_) {
    return null;
  }
}

void _onPosition(double lat, double lon) {
  final r = _tracker.update(lat: lat, lon: lon, places: _places, now: DateTime.now());
  for (final e in r.events) {
    _events.add(e);
  }
  _persistInside();
  final u = r.unknownPlaceAt;
  if (u != null) _notifyUnknownPlace(u.lat, u.lon);
}

Future<void> _persistInside() async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(kPrefsGeofenceInside, _tracker.inside.toList());
  } catch (_) {}
}

Future<void> _notifyUnknownPlace(double lat, double lon) async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString(kPrefsUnknownPlace, '$lat,$lon');
    await scheduleReminder(
      id: 'unknown-place',
      title: PlacesStrings.unknownTitle,
      body: PlacesStrings.unknownBody,
      at: DateTime.now().add(const Duration(seconds: 1)),
    );
  } catch (_) {}
}

/// For M4's background dispatcher (workmanager task `yawmi.geofence.check`): after bootstrapRepos() and
/// initTripTracking(), takes one low-power fix and emits any enter/leave events.
Future<void> runGeofenceCheckOnce() async {
  try {
    if (!await _trackingEnabled()) return;
    if (await ensureLocationAccess() != LocationAccess.granted) return;
    final prefs = await SharedPreferences.getInstance();
    final tracker = GeofenceTracker(initialInside: (prefs.getStringList(kPrefsGeofenceInside) ?? const []).toSet());
    final places = await repoOf<Place>().list();
    final pos = await currentPosition(accuracy: LocationAccuracy.low);
    if (pos == null) return;
    final r = tracker.update(lat: pos.latitude, lon: pos.longitude, places: places, now: DateTime.now());
    for (final e in r.events) {
      _events.add(e);
    }
    await prefs.setStringList(kPrefsGeofenceInside, tracker.inside.toList());
  } catch (_) {}
}
