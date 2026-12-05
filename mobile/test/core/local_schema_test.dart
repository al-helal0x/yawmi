// OWNER: Member 4. Local SQLite schema + migration statements (pure SQL strings; the real database needs a device).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/db/local_schema.dart';
import 'package:yawmi/shared/registry.dart';

void main() {
  test('a new database creates every synced table (+ dirty index) and sync_meta', () {
    final sql = createStatements().join('\n');
    for (final t in kSyncTables) {
      expect(sql.contains('CREATE TABLE IF NOT EXISTS "$t" ('), true);
      expect(sql.contains('"${t}_dirty_idx"'), true);
    }
    expect(sql.contains('sync_meta'), true);
    expect(sql.contains('json TEXT NOT NULL'), true); // new contract columns live inside the json document
  });

  test('v1 -> v2 (phase 3) resets the pull cursors so rows are re-downloaded with the new columns', () {
    final up = upgradeStatements(1, 2);
    expect(up.contains('DELETE FROM sync_meta'), true);
    expect(kLocalDbVersion, 2);
  });

  test('upgrade is additive: never drops tables or deletes rows, and is idempotent (IF NOT EXISTS)', () {
    for (final sql in upgradeStatements(1, 2)) {
      expect(sql.toUpperCase().contains('DROP '), false);
      if (sql.startsWith('DELETE')) {
        expect(sql, 'DELETE FROM sync_meta'); // only the cursors
      } else {
        expect(sql.contains('IF NOT EXISTS'), true);
      }
    }
  });

  test('already at v2: no cursor reset', () {
    expect(upgradeStatements(2, 2).contains('DELETE FROM sync_meta'), false);
  });
}
