// OWNER: Member 5
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'geofence_service.dart' show kPrefsUnknownPlace;

final placesProvider = StreamProvider<List<Place>>((ref) => repoOf<Place>().watch());

/// Saved dwell spot the user has not named yet: (lat, lon) or null.
final pendingUnknownPlaceProvider = FutureProvider.autoDispose<({double lat, double lon})?>((ref) async {
  try {
    final raw = (await SharedPreferences.getInstance()).getString(kPrefsUnknownPlace);
    if (raw == null) return null;
    final p = raw.split(',');
    final lat = double.tryParse(p[0]);
    final lon = double.tryParse(p[1]);
    return (lat == null || lon == null) ? null : (lat: lat, lon: lon);
  } catch (_) {
    return null;
  }
});

Future<void> clearPendingUnknownPlace() async {
  try {
    await (await SharedPreferences.getInstance()).remove(kPrefsUnknownPlace);
  } catch (_) {}
}
