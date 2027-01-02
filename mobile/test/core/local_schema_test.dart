// OWNER: Member 4. Local SQLite schema + migration statements (pure SQL strings; the real database needs a device).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/db/local_schema.dart';
import 'package:yawmi/core/sync/sync_v2.dart';
import 'package:yawmi/shared/registry.dart';

void main() {
  test('a new database creates every synced table (+ dirty index) and sync_meta', () {
    final sql = createStatements().join('\n');
    for (final t in kSyncTables) {
      expect(sql.contains('CREATE TABLE IF NOT EXISTS "$t" ('), true);
      expect(sql.contains('"${t}_dirty_idx"'), true);
    }
    expect(sql.contains('sync_meta'), true);
    expect(sql.contains('json TEXT NOT NULL'), true); // contract columns live inside the json document
  });

  test('v3: only routines has the anchor columns, created with the table, plus their index', () {
    final create = createStatements();
    final routines = create.firstWhere((s) => s.startsWith('CREATE TABLE IF NOT EXISTS "routines"'));
    expect(routines.contains('anchor_routine_id TEXT'), true);
    expect(routines.contains('anchor_side TEXT'), true);
    for (final s in create.where((s) => s.startsWith('CREATE TABLE') && !s.contains('"routines"'))) {
      expect(s.contains('anchor_'), false);
    }
    expect(create.contains('CREATE INDEX IF NOT EXISTS routines_anchor_idx ON routines (anchor_routine_id)'), true);
    expect(kLocalDbVersion, 9); // raised in phase 4, round E, round G and round R
  });

  test('v2 -> v3 adds the two columns BEFORE creating their index, then asks for a backfill', () {
    final up = upgradeStatements(2, 3);
    final a1 = up.indexOf('ALTER TABLE routines ADD COLUMN anchor_routine_id TEXT');
    final a2 = up.indexOf('ALTER TABLE routines ADD COLUMN anchor_side TEXT');
    final idx = up.indexWhere((s) => s.contains('routines_anchor_idx'));
    expect(a1 >= 0 && a2 >= 0, true);
    expect(idx > a1 && idx > a2, true);
    expect(needsAnchorBackfill(2, 3), true);
    expect(up.contains('DELETE FROM sync_meta'), false); // no re-pull needed for a v2 install
  });

  test('v1 -> v3 does both: cursor reset (phase 3 columns) and anchor columns', () {
    final up = upgradeStatements(1, 3);
    expect(up.contains('DELETE FROM sync_meta'), true);
    expect(up.any((s) => s.startsWith('ALTER TABLE routines ADD COLUMN anchor_side')), true);
    expect(needsAnchorBackfill(1, 3), true);
  });

  test('already current (3 -> 3): no ALTER, no cursor reset, nothing to backfill', () {
    final up = upgradeStatements(3, 3);
    expect(up.any((s) => s.startsWith('ALTER')), false);
    expect(up.contains('DELETE FROM sync_meta'), false);
    expect(needsAnchorBackfill(3, 3), false);
  });

  test('upgrades never drop anything and only delete the pull cursors', () {
    for (final from in [1, 2]) {
      for (final sql in upgradeStatements(from, 3)) {
        expect(sql.toUpperCase().contains('DROP '), false);
        if (sql.startsWith('DELETE')) expect(sql, 'DELETE FROM sync_meta');
        if (!sql.startsWith('DELETE') && !sql.startsWith('ALTER')) expect(sql.contains('IF NOT EXISTS'), true);
      }
    }
  });

  test('v8 -> v9 only adds the sync columns and resets the pull cursors: unsent rows are untouched', () {
    final up = upgradeStatements(8, 9);
    for (final t in kSyncTables) {
      for (final c in kSyncStateColumns) {
        expect(up.contains('ALTER TABLE "$t" ADD COLUMN $c'), true);
      }
    }
    expect(up.where((s) => s.startsWith('DELETE')).toList(), ['DELETE FROM sync_meta']);
    expect(up.any((s) => s.toUpperCase().contains('DROP ') || s.startsWith('UPDATE')), false);
  });

  test('a v8 dirty row reads as unknown base_rev, and the state survives a round trip through the columns', () {
    final old = stateFromColumns({'json': '{"id":"g1","updated_at":"2026-12-01T00:00:00.000Z","deleted_at":null}', 'dirty': 1});
    expect(old.dirty, true);
    expect(old.baseRev, null);
    expect(old.writeId, null);
    expect(old.sent, isEmpty);
    expect(old.conflict, null);

    final state = SyncRowState(data: old.data, dirty: true, baseRev: 2, writeId: 'w2', sent: const ['w1'], conflict: const {'id': 'g1', 'rev': 3});
    expect(stateFromColumns(columnsFromState('goals', state)).toJson(), state.toJson());
  });

  test('anchorColumnsOf copies the two json fields (null for an ordinary routine)', () {
    expect(anchorColumnsOf({'anchor_routine_id': 'r1', 'anchor_side': 'before'}), (anchorId: 'r1', side: 'before'));
    expect(anchorColumnsOf({'anchor_routine_id': null, 'anchor_side': null}), (anchorId: null, side: null));
    expect(anchorColumnsOf({'title': 'x'}), (anchorId: null, side: null));
    expect(anchorColumnsOf({'anchor_routine_id': '', 'anchor_side': ''}), (anchorId: null, side: null));
  });
}
