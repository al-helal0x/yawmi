// OWNER: Member 4. Backup of the round E columns (migration 0013): a round trip, old files with the defaults, invalid values.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/db/local_schema.dart';
import 'package:yawmi/features/settings/backup/backup_logic.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-12-20T00:00:00.000Z';

String _id(String short) => '00000000-0000-4000-8000-${short.padLeft(12, '0')}'; // the importer wants UUIDs

Map<String, dynamic> _row(String id, Map<String, dynamic> extra) => {'id': _id(id), 'created_at': _stamp, 'updated_at': _stamp, ...extra};

ImportPlan _plan(Map<String, List<Map<String, dynamic>>> tables) =>
    planImport(parseBackup(utf8.encode(jsonEncode({'format': 'yawmi-backup', 'version': 2, 'tables': tables}))), local: const {}, includeSettings: true);

Map<String, dynamic> _written(ImportPlan p, String table) => p.writes.firstWhere((w) => w.table == table).entity.toJson();

void main() {
  test('the local database is at version 5 and a v4 install resets its pull cursors once', () {
    expect(kLocalDbVersion, 5);
    expect(upgradeStatements(4, 5).where((s) => s == 'DELETE FROM sync_meta').length, 1);
    expect(upgradeStatements(3, 5).where((s) => s == 'DELETE FROM sync_meta').length, 1);
    expect(upgradeStatements(5, 5).contains('DELETE FROM sync_meta'), false);
    expect(upgradeStatements(4, 5).any((s) => s.startsWith('ALTER')), false);
  });

  test('export -> import keeps every round E column', () {
    final tables = {
      'user_settings': [
        UserSettings.fromJson(_row('1', {
          'field_mode': true,
          'field_state': {
            'skipped': {'r1:2026-12-19': '2026-12-19T10:00:00Z'}
          }
        })).toJson()
      ],
      'goals': [Goal.fromJson(_row('2', {'title': 'قراءة', 'domain': 'reading', 'weekly_target_min': 60, 'unit': 'both', 'weekly_target_pages': 70, 'active': true})).toJson()],
      'activities': [
        Activity.fromJson(_row('3', {'title': 'قراءة', 'domain': 'reading', 'started_at': _stamp, 'duration_min': 30, 'status': 'done', 'pages': 12})).toJson()
      ],
      'ideas': [
        Idea.fromJson(_row('4', {'title': 'مهمة', 'kind': 'task', 'status': 'active', 'priority': 1, 'remind_before_min': [60, 1440], 'group_name': 'مشتريات'})).toJson()
      ],
    };
    final doc = buildBackup(tables, DateTime.utc(2026, 12, 20));
    final plan = planImport(parseBackup(utf8.encode(jsonEncode(doc))), local: const {}, includeSettings: true);
    expect(plan.totalInvalid, 0);
    expect(plan.strippedColumns, isEmpty);
    expect(_written(plan, 'user_settings')['field_mode'], true);
    expect((_written(plan, 'user_settings')['field_state'] as Map)['skipped'], {'r1:2026-12-19': '2026-12-19T10:00:00Z'});
    final g = _written(plan, 'goals');
    expect([g['unit'], g['weekly_target_pages']], ['both', 70]);
    expect(_written(plan, 'activities')['pages'], 12);
    final i = _written(plan, 'ideas');
    expect([i['remind_before_min'], i['group_name']], [[60, 1440], 'مشتريات']);
  });

  test('an old file without the columns imports with the defaults', () {
    final plan = _plan({
      'user_settings': [_row('1', {})],
      'goals': [_row('2', {'title': 'قراءة', 'domain': 'reading', 'weekly_target_min': 60, 'active': true})],
      'activities': [_row('3', {'title': 'x', 'domain': 'other', 'started_at': _stamp, 'duration_min': 5, 'status': 'done'})],
      'ideas': [_row('4', {'title': 'x', 'kind': 'task', 'status': 'inbox', 'priority': 0})],
    });
    expect(plan.totalInvalid, 0);
    expect(plan.writes.length, 4);
    final s = _written(plan, 'user_settings');
    expect([s['field_mode'], s['field_state']], [false, <String, dynamic>{}]);
    final g = _written(plan, 'goals');
    expect([g['unit'], g['weekly_target_pages']], ['minutes', 0]);
    expect(_written(plan, 'activities')['pages'], isNull);
    final i = _written(plan, 'ideas');
    expect([i['remind_before_min'], i['group_name']], [<int>[], null]);
  });

  test('a value the server would refuse makes only that row invalid', () {
    expect(fieldColumnsInvalid('goals', {'unit': 'hours'}), true);
    expect(fieldColumnsInvalid('goals', {'unit': 'pages', 'weekly_target_pages': -1}), true);
    expect(fieldColumnsInvalid('goals', {'unit': 'both', 'weekly_target_pages': 0}), false);
    expect(fieldColumnsInvalid('activities', {'pages': -3}), true);
    expect(fieldColumnsInvalid('activities', {'pages': 'x'}), true);
    expect(fieldColumnsInvalid('activities', {'pages': null}), false);
    expect(fieldColumnsInvalid('ideas', {'remind_before_min': [1, 2, 3, 4, 5, 6]}), true);
    expect(fieldColumnsInvalid('ideas', {'remind_before_min': [0]}), true);
    expect(fieldColumnsInvalid('ideas', {'remind_before_min': [43201]}), true);
    expect(fieldColumnsInvalid('ideas', {'remind_before_min': [1, 43200]}), false);
    expect(fieldColumnsInvalid('ideas', {'group_name': ''}), true);
    expect(fieldColumnsInvalid('ideas', {'group_name': 'x' * 61}), true);
    expect(fieldColumnsInvalid('ideas', {'group_name': 'x' * 60}), false);
    expect(fieldColumnsInvalid('user_settings', {'field_state': 'x'}), true);
    expect(fieldColumnsInvalid('user_settings', {'field_mode': 'yes'}), true);
    expect(fieldColumnsInvalid('places', {'unit': 'whatever'}), false);

    final plan = _plan({
      'goals': [
        _row('2', {'title': 'a', 'domain': 'reading', 'weekly_target_min': 60, 'unit': 'hours', 'active': true}),
        _row('5', {'title': 'b', 'domain': 'reading', 'weekly_target_min': 60, 'unit': 'pages', 'weekly_target_pages': 5, 'active': true}),
      ],
    });
    expect([plan.totalInvalid, plan.writes.length], [1, 1]);
  });
}
