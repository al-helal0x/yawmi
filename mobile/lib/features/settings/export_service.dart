// OWNER: Member 4. "Export my data": Edge Function `export-data` when signed in, local JSON otherwise.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/env.dart';
import '../../shared/entity.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../../shared/time_utils.dart';

Future<List<Map<String, dynamic>>> _rows<T extends Entity>() async => [for (final e in await repoOf<T>().list()) e.toJson()];

/// Builds `{ exported_at, tables: { <table>: [rows] } }` from the local repos (live rows only).
Future<Map<String, dynamic>> buildLocalExport() async => {
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'source': 'local',
      'tables': {
        'user_settings': await _rows<UserSettings>(),
        'places': await _rows<Place>(),
        'goals': await _rows<Goal>(),
        'routines': await _rows<Routine>(),
        'events': await _rows<CalEvent>(),
        'trips': await _rows<Trip>(),
        'sleep_logs': await _rows<SleepLog>(),
        'activities': await _rows<Activity>(),
        'journal_entries': await _rows<JournalEntry>(),
        'ideas': await _rows<Idea>(),
        'prayer_cache': await _rows<PrayerDay>(),
      },
    };

Future<Map<String, dynamic>> _fetchExport() async {
  if (!kIsDemo) {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentSession != null) {
        final res = await client.functions.invoke('export-data', method: HttpMethod.get).timeout(const Duration(seconds: 30));
        if (res.status == 200 && res.data is Map) return Map<String, dynamic>.from(res.data as Map);
      }
    } catch (e) {
      debugPrint('export-data failed, exporting local copy: $e');
    }
  }
  return buildLocalExport();
}

/// Writes the export to the app documents folder and returns the file path.
Future<String> exportData() async {
  final data = await _fetchExport();
  final dir = await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/yawmi-export-${toIsoDate(DateTime.now())}.json');
  await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
  return file.path;
}
