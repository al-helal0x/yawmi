// OWNER: Member 4. Local SQLite schema + migrations as plain SQL strings (no sqflite import => unit-testable).
//
// Every entity is stored as `json` (the full row exactly as the contract's toJson()) beside the columns the sync
// engine needs. So NEW CONTRACT COLUMNS (phase 3: routines.days_mask/day_overrides/from_place_id/to_place_id/
// margin_min/learn, events.actual_*_at/from_place_id/to_place_id, user_settings.bedtime_prayer/…/trip_margin_min)
// need no SQL column: they live inside `json` and old rows read with the model defaults.
//
// What a new column DOES need: rows pulled before the app knew the column have no value for it although the server
// may (a routine made multi-day on the web). The incremental pull would never fetch them again, so version 2 resets
// the pull cursors: the next sync re-downloads every table and `applyRemote` refreshes all clean rows.
import '../../shared/registry.dart';

/// Version 1: first release (phases 1-2). Version 2: phase 3 columns (cursor reset).
const int kLocalDbVersion = 2;

const String kSyncMetaDdl = 'CREATE TABLE IF NOT EXISTS sync_meta (table_name TEXT PRIMARY KEY, last_pulled_at TEXT)';

List<String> tableDdl(String t) => [
      'CREATE TABLE IF NOT EXISTS "$t" ('
          'id TEXT PRIMARY KEY, json TEXT NOT NULL, updated_at TEXT NOT NULL, '
          'deleted_at TEXT, dirty INTEGER NOT NULL DEFAULT 0)',
      'CREATE INDEX IF NOT EXISTS "${t}_dirty_idx" ON "$t" (dirty)',
    ];

/// Statements for a brand-new database.
List<String> createStatements() => [for (final t in kSyncTables) ...tableDdl(t), kSyncMetaDdl];

/// Statements that bring a database from [oldVersion] to [newVersion]. Never drops a table or a row (dirty rows =
/// unsynced work must survive); idempotent (`IF NOT EXISTS`).
List<String> upgradeStatements(int oldVersion, int newVersion) {
  final out = <String>[for (final t in kSyncTables) ...tableDdl(t), kSyncMetaDdl];
  if (oldVersion < 2 && newVersion >= 2) {
    // phase 3: rows cached by an older build lack the new columns -> force a full re-pull on the next sync
    out.add('DELETE FROM sync_meta');
  }
  return out;
}
