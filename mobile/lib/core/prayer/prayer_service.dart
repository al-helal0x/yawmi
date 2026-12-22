// OWNER: Member 4. Prayer times: local cache -> Edge Function `prayer-times` (signed-in) -> any cached row of the same date.
// Aladhan is called directly ONLY in the Demo (it has no backend); a real build never sends coordinates to a third party
// (contracts/phase4_field.md §7). With no times at all the UI gets the flagged approximate day (no blocks, a neutral note).
// Never throws: the UI always gets a PrayerDay.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/env.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';
import '../db/repo_bootstrap.dart' show localDatabase;
import 'prayer_load_logic.dart';
import 'prayer_logic.dart';

export 'prayer_logic.dart';

class PrayerService {
  PrayerService({http.Client? client}) : _http = client ?? http.Client();
  final http.Client _http;

  final Map<String, PrayerDay> _memory = {}; // Aladhan results we must not persist (see _persistable)
  final Map<String, Future<PrayerDay>> _inFlight = {};

  String _key(String date, int method, double lat, double lng) => '$date|$method|${lat.toStringAsFixed(2)}|${lng.toStringAsFixed(2)}';

  /// Times for [date] using the user's location/method (defaults until onboarding is done).
  Future<PrayerDay> forDate(DateTime date, {UserSettings? settings}) {
    final lat = settings?.latitude ?? kDefaultLatitude;
    final lng = settings?.longitude ?? kDefaultLongitude;
    final method = settings?.prayerMethod ?? kDefaultPrayerMethod;
    final iso = toIsoDate(date);
    final key = _key(iso, method, lat, lng);
    // NOTE: the whenComplete callback must use a block body. `() => _inFlight.remove(key)` returns the very
    // future being completed, and whenComplete waits for a returned future => the request would never finish.
    return _inFlight[key] ??= _load(iso, lat, lng, method, key).whenComplete(() {
      _inFlight.remove(key);
    });
  }

  /// Warms the cache for [days] days starting at [from] (default 7).
  Future<void> prefetch(DateTime from, {int days = 7, UserSettings? settings}) async {
    for (var i = 0; i < days; i++) {
      try {
        await forDate(DateTime(from.year, from.month, from.day + i), settings: settings);
      } catch (_) {}
    }
  }

  Future<PrayerDay> _load(String iso, double lat, double lng, int method, String key) async {
    final load = await resolvePrayerDay(
      cached: () async => _memory[key] ?? await _fromRepo(iso, lat, lng, method),
      edge: () => kIsDemo ? Future<PrayerDay?>.value(null) : _fetchEdge(iso, lat, lng, method),
      sameDate: () => _anyOfDate(iso),
      direct: kIsDemo ? () => _fetchAladhan(iso, lat, lng, method) : null, // never in a real build
    );
    final day = load.day;
    if (day == null) return fallbackPrayerDay(iso, latitude: lat, longitude: lng, method: method); // flagged: no blocks, a note
    if (load.source == PrayerSource.direct) {
      // Demo repos are in memory: safe to keep and reuse.
      try {
        await repoOf<PrayerDay>().upsert(day);
      } catch (_) {}
    }
    return day;
  }

  /// Any cached row of [iso] (whatever method or place it was fetched for): better than no times at all.
  Future<PrayerDay?> _anyOfDate(String iso) async {
    final all = await repoOf<PrayerDay>().list();
    PrayerDay? best;
    for (final d in all) {
      if (d.deletedAt == null && d.date == iso && !isFallbackPrayer(d) && (best == null || d.updatedAt.isAfter(best.updatedAt))) best = d;
    }
    return best;
  }

  Future<PrayerDay?> _fromRepo(String iso, double lat, double lng, int method) async {
    try {
      final all = await repoOf<PrayerDay>().list();
      for (final d in all) {
        if (prayerCacheMatches(d, date: iso, method: method, latitude: lat, longitude: lng)) return d;
      }
    } catch (_) {}
    return null;
  }

  Future<PrayerDay?> _fetchEdge(String iso, double lat, double lng, int method) async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentSession == null) return null;
      final res = await client.functions
          .invoke('prayer-times', body: {'date': iso, 'latitude': lat, 'longitude': lng, 'method': method})
          .timeout(const Duration(seconds: 15));
      final data = res.data;
      if (res.status != 200 || data is! Map) return null;
      final day = PrayerDay.fromJson(Map<String, dynamic>.from(data));
      final db = localDatabase;
      if (db != null) {
        await db.applyRemote(PrayerDay.table, day.toJson()); // stored clean (dirty=0): it already exists on the server
      } else {
        await repoOf<PrayerDay>().upsert(day);
      }
      return day;
    } catch (e) {
      debugPrint('prayer-times edge function failed: $e');
      return null;
    }
  }

  Future<PrayerDay?> _fetchAladhan(String iso, double lat, double lng, int method) async {
    try {
      final uri = Uri.https('api.aladhan.com', '/v1/timings/${aladhanDate(iso)}', {
        'latitude': '$lat',
        'longitude': '$lng',
        'method': '$method',
      });
      final res = await _http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      if (body is! Map<String, dynamic>) return null;
      return prayerDayFromAladhan(body, date: iso, latitude: lat, longitude: lng, method: method);
    } catch (e) {
      debugPrint('aladhan failed: $e');
      return null;
    }
  }
}

final PrayerService prayerService = PrayerService();
