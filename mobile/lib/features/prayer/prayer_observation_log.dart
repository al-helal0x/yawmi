// OWNER: Member 4. The local measurement log of the prayer flow (contracts/phase4_prayer.md §1, phase4_field.md §5):
// kept ON THIS PHONE only, never synced, backed up or exported. It feeds rule C (prayer_calibration.dart) unchanged.
// Pure Dart: the storage is passed in (shared_preferences in the app, a memory string in the tests).
import 'dart:convert';

import 'prayer_calibration.dart';

/// `shared_preferences` key of the log.
const String kPrayerObservationsPrefsKey = 'yawmi.prayer.obs.v1';

/// Entries kept (the oldest are dropped).
const int kPrayerObservationCapacity = 600;

abstract class ObservationStore {
  Future<String?> read();
  Future<void> write(String value);
}

class PrayerObservationLog {
  PrayerObservationLog(this.store, {this.capacity = kPrayerObservationCapacity, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final ObservationStore store;
  final int capacity;
  final DateTime Function() _clock;

  Future<List<Map<String, dynamic>>> _load() async {
    final raw = await store.read();
    if (raw == null || raw.isEmpty) return [];
    try {
      final j = jsonDecode(raw);
      if (j is! List) return [];
      return [for (final e in j) if (e is Map) Map<String, dynamic>.from(e)];
    } catch (_) {
      return []; // a damaged log is just empty
    }
  }

  /// Every stored observation, in the shape rule C takes.
  Future<List<PrayerObservation>> observations() async {
    final out = <PrayerObservation>[];
    for (final e in await _load()) {
      final kind = e['kind'];
      final minutes = e['minutes'];
      if (kind is! String || minutes is! int) continue;
      out.add(PrayerObservation(kind: kind, minutes: minutes, venue: e['venue'] as String?, prayer: e['prayer'] as String?));
    }
    return out;
  }

  /// Adds the three parts of one prayer trip. [ref] makes it idempotent: a ref already in the log adds nothing
  /// (returns false). No location, no title: only the venue name and minutes.
  Future<bool> addTrip({required String ref, required String venue, required int walkMin, required int prayerMin, required int returnMin}) async {
    final all = await _load();
    if (all.any((e) => e['ref'] == ref)) return false;
    final at = _clock().toUtc().toIso8601String();
    for (final x in [('walk', walkMin), ('prayer', prayerMin), ('return', returnMin)]) {
      all.add({'ref': ref, 'kind': x.$1, 'venue': venue, 'minutes': x.$2, 'at': at});
    }
    final kept = all.length > capacity ? all.sublist(all.length - capacity) : all;
    await store.write(jsonEncode(kept));
    return true;
  }

  Future<int> count() async => (await _load()).length;
}
