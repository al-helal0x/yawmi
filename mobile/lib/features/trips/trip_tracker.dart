// OWNER: Member 5. Automatic trips from geofence events. Off by default (`tracking_enabled`).
// init* never throws.
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../places/geofence_service.dart';
import 'trip_logic.dart';

/// Asked-once flag of the first-open consent dialog (trips page).
const String kPrefsTrackingPrompted = 'trips_tracking_prompted';
const String kPrefsTripPending = 'trip_pending_left'; // "placeId|isoTime"

StreamSubscription<PlaceEvent>? _sub;
TripBuilder _builder = TripBuilder();

Future<bool> isTripTrackingEnabled() async {
  try {
    return (await SharedPreferences.getInstance()).getBool(kPrefsTrackingEnabled) ?? false;
  } catch (_) {
    return false;
  }
}

/// Turns tracking on/off. Turning it on asks for location permission (the user just asked for it).
Future<LocationAccess> setTripTrackingEnabled(bool enabled) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kPrefsTrackingEnabled, enabled);
    if (!enabled) {
      _builder.pending = null;
      await prefs.remove(kPrefsTripPending);
      await stopGeofences(); // no more background location once tracking is off
      return LocationAccess.granted;
    }
    return await startGeofences(requestPermission: true);
  } catch (_) {
    return LocationAccess.unsupported;
  }
}

Future<void> initTripTracking() async {
  try {
    _builder = TripBuilder(pending: await _loadPending());
    _sub ??= placeEvents.listen(_onEvent, onError: (_) {});
  } catch (_) {
    // optional feature
  }
}

Future<PendingLeave?> _loadPending() async {
  final raw = (await SharedPreferences.getInstance()).getString(kPrefsTripPending);
  if (raw == null) return null;
  final i = raw.indexOf('|');
  if (i <= 0) return null;
  final at = DateTime.tryParse(raw.substring(i + 1));
  return at == null ? null : PendingLeave(raw.substring(0, i), at);
}

Future<void> _savePending() async {
  final prefs = await SharedPreferences.getInstance();
  final p = _builder.pending;
  if (p == null) {
    await prefs.remove(kPrefsTripPending);
  } else {
    await prefs.setString(kPrefsTripPending, '${p.placeId}|${p.at.toIso8601String()}');
  }
}

Future<void> _onEvent(PlaceEvent e) async {
  try {
    if (!await isTripTrackingEnabled()) return;
    final trip = _builder.onEvent(e);
    await _savePending();
    if (trip != null) await repoOf<Trip>().upsert(trip);
  } catch (_) {}
}

/// Has the first-open consent question already been asked?
Future<bool> hasPromptedTracking() async {
  try {
    return (await SharedPreferences.getInstance()).getBool(kPrefsTrackingPrompted) ?? false;
  } catch (_) {
    return true; // if prefs are unavailable, do not nag
  }
}

Future<void> markTrackingPrompted() async {
  try {
    await (await SharedPreferences.getInstance()).setBool(kPrefsTrackingPrompted, true);
  } catch (_) {}
}
