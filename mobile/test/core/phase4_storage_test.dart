// OWNER: Member 4. Phase 4 storage: local DB v4 (cursor reset) and the two optional backup fields.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/db/local_schema.dart';
import 'package:yawmi/features/settings/backup/backup_logic.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-12-01T00:00:00.000Z';
const _placeId = '00000000-0000-4000-8000-0000000000b1';
const _settingsId = '00000000-0000-4000-8000-0000000000e1';

Map<String, dynamic> _place([Map<String, dynamic> extra = const {}]) =>
    {'id': _placeId, 'created_at': _stamp, 'updated_at': _stamp, 'name': 'المسجد', 'latitude': 1, 'longitude': 2, ...extra};

Map<String, dynamic> _settings([Map<String, dynamic> extra = const {}]) =>
    {'id': _settingsId, 'created_at': _stamp, 'updated_at': _stamp, ...extra};

ImportPlan _import(Map<String, List<Map<String, dynamic>>> tables) => planImport(
    parseBackup(utf8.encode(jsonEncode({'format': 'yawmi-backup', 'version': 2, 'tables': tables}))),
    local: const {},
    includeSettings: true);

void main() {
  group('local database v4', () {
    test('version is 6 (round G raised it from 5)', () => expect(kLocalDbVersion, 6));

    test('v3 -> v4 resets the pull cursors once and alters nothing', () {
      final up = upgradeStatements(3, 4);
      expect(up.where((s) => s == 'DELETE FROM sync_meta').length, 1);
      expect(up.any((s) => s.startsWith('ALTER') || s.toUpperCase().contains('DROP ')), false);
      expect(needsAnchorBackfill(3, 4), false);
    });

    test('older installs also get one reset (and the v3 columns)', () {
      for (final from in [1, 2]) {
        final up = upgradeStatements(from, 4);
        expect(up.where((s) => s == 'DELETE FROM sync_meta').length, 1);
        expect(up.any((s) => s.startsWith('ALTER TABLE routines ADD COLUMN anchor_side')), true);
      }
    });

    test('already on v4: no reset', () => expect(upgradeStatements(4, 4).contains('DELETE FROM sync_meta'), false));

    test('the new columns live inside json: no SQL column', () {
      final sql = createStatements().join('\n');
      expect(sql.contains('prayer_settings') || sql.contains('prayer_venue'), false);
    });
  });

  group('backup', () {
    final prayerSettings = {
      'iqama_offset_min': {'fajr': 25}
    };

    test('export -> import keeps both fields and does not strip them', () {
      final tables = {
        'user_settings': [UserSettings.fromJson(_settings({'prayer_settings': prayerSettings})).toJson()],
        'places': [Place.fromJson(_place({'prayer_venue': 'mosque_campus'})).toJson()],
      };
      final doc = buildBackup(tables, DateTime.utc(2026, 12, 12));
      final plan = planImport(parseBackup(utf8.encode(jsonEncode(doc))), local: const {}, includeSettings: true);
      expect(plan.strippedColumns, isEmpty);
      expect(plan.writes.firstWhere((w) => w.table == 'user_settings').entity.toJson()['prayer_settings'], prayerSettings);
      expect(plan.writes.firstWhere((w) => w.table == 'places').entity.toJson()['prayer_venue'], 'mosque_campus');
    });

    test('an old file without the fields imports with null', () {
      final plan = _import({
        'user_settings': [_settings()],
        'places': [_place()]
      });
      expect(plan.totalInvalid, 0);
      for (final w in plan.writes) {
        expect(w.entity.toJson()[w.table == 'places' ? 'prayer_venue' : 'prayer_settings'], isNull);
      }
      expect(plan.writes.length, 2);
    });

    test('a value the server would refuse makes only that row invalid', () {
      expect(_import({'places': [_place({'prayer_venue': 'home'})]}).preview['places']!.invalid, 1);
      expect(_import({'places': [_place({'prayer_venue': 'x'})]}).preview['places']!.invalid, 1);
      expect(_import({'user_settings': [_settings({'prayer_settings': 'yes'})]}).preview['user_settings']!.invalid, 1);
    });
  });
}
