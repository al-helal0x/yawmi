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
import 'dart:convert';

import '../../shared/registry.dart';
import '../sync/sync_v2.dart';

/// Version 1: first release (phases 1-2). Version 2: phase 3 columns (cursor reset).
/// Version 3: `routines.anchor_routine_id` / `anchor_side` become real, indexed columns (rule T: a trip leg is a
/// routine glued to its anchor; finding the legs of an anchor must not decode every row).
/// Version 4: phase 4 columns `user_settings.prayer_settings` / `places.prayer_venue` (inside `json`; cursor reset).
/// Version 5: round E columns (`field_mode`, `field_state`, `goals.unit`, `weekly_target_pages`, `activities.pages`,
/// `ideas.remind_before_min`, `group_name`; all inside `json`, so only a cursor reset is needed).
const int kLocalDbVersion = 9;

/// Version 6: round G tables `quran_segments` / `quran_tests` + `user_settings.quran` (new tables, then a cursor reset).
/// Version 7: round L tables `habits` / `habit_logs` (new tables, then a cursor reset).
/// Version 8: round M tables `step_lists` / `step_logs` (new tables, then a cursor reset).
/// Version 9: round R sync state (contracts/sync_v2.md) in real columns, outside `json` (then a cursor reset, so that
/// clean rows get their `rev`). Rows that were dirty keep `base_rev` NULL = unknown.

/// `base_rev` is the server `rev` of a clean row, and the `rev` an edit was made on for a dirty one.
const List<String> kSyncStateColumns = ['base_rev INTEGER', 'write_id TEXT', 'sent TEXT', 'conflict TEXT'];

/// Added by ALTER for new and old databases alike, so that a table created during an upgrade gets them once.
List<String> syncStateDdl() => [
      for (final t in kSyncTables)
        for (final c in kSyncStateColumns) 'ALTER TABLE "$t" ADD COLUMN $c',
    ];

/// The sync state of a stored row.
SyncRowState stateFromColumns(Map<String, Object?> row) {
  final sent = row['sent'] as String?;
  final conflict = row['conflict'] as String?;
  return SyncRowState(
    data: Map<String, dynamic>.from(jsonDecode(row['json'] as String) as Map),
    dirty: row['dirty'] == 1,
    baseRev: row['base_rev'] as int?,
    writeId: row['write_id'] as String?,
    sent: sent == null ? const [] : List<String>.from(jsonDecode(sent) as List),
    conflict: conflict == null ? null : Map<String, dynamic>.from(jsonDecode(conflict) as Map),
  );
}

/// Every column of a row that holds [state].
Map<String, Object?> columnsFromState(String table, SyncRowState state) {
  final json = state.data;
  final v = <String, Object?>{
    'id': json['id'] as String,
    'json': jsonEncode(json),
    'updated_at': json['updated_at'] as String,
    'deleted_at': json['deleted_at'] as String?,
    'dirty': state.dirty ? 1 : 0,
    'base_rev': state.baseRev,
    'write_id': state.writeId,
    'sent': state.sent.isEmpty ? null : jsonEncode(state.sent),
    'conflict': state.conflict == null ? null : jsonEncode(state.conflict),
  };
  if (table == 'routines') {
    final a = anchorColumnsOf(json);
    v[kRoutinesAnchorColumn] = a.anchorId;
    v[kRoutinesAnchorSideColumn] = a.side;
  }
  return v;
}

/// Extra real columns of the `routines` table (copied from the row's json on every write).
const String kRoutinesAnchorColumn = 'anchor_routine_id';
const String kRoutinesAnchorSideColumn = 'anchor_side';
const String kRoutinesAnchorIndex = 'routines_anchor_idx';

/// The two anchor columns of a routine json (null for an ordinary routine).
({String? anchorId, String? side}) anchorColumnsOf(Map<String, dynamic> json) {
  final id = json['anchor_routine_id'];
  final side = json['anchor_side'];
  return (anchorId: id is String && id.isNotEmpty ? id : null, side: side is String && side.isNotEmpty ? side : null);
}

const String kSyncMetaDdl = 'CREATE TABLE IF NOT EXISTS sync_meta (table_name TEXT PRIMARY KEY, last_pulled_at TEXT)';

List<String> tableDdl(String t) => [
      'CREATE TABLE IF NOT EXISTS "$t" ('
          'id TEXT PRIMARY KEY, json TEXT NOT NULL, updated_at TEXT NOT NULL, '
          'deleted_at TEXT, dirty INTEGER NOT NULL DEFAULT 0'
          '${t == 'routines' ? ', $kRoutinesAnchorColumn TEXT, $kRoutinesAnchorSideColumn TEXT' : ''})',
      'CREATE INDEX IF NOT EXISTS "${t}_dirty_idx" ON "$t" (dirty)',
    ];

const String _anchorIndexDdl = 'CREATE INDEX IF NOT EXISTS $kRoutinesAnchorIndex ON routines ($kRoutinesAnchorColumn)';

/// Statements for a brand-new database.
List<String> createStatements() => [for (final t in kSyncTables) ...tableDdl(t), ...syncStateDdl(), _anchorIndexDdl, kSyncMetaDdl];

/// Statements that bring a database from [oldVersion] to [newVersion]. Never drops a table or a row (dirty rows =
/// unsynced work must survive). The only non-idempotent statements are the `ALTER TABLE ... ADD COLUMN` of v3 and v9,
/// which run once, when the old version is below that number. After running them the caller must also backfill the two
/// columns from each routine's json ([anchorColumnsOf]) — json1 is not guaranteed on every Android SQLite.
List<String> upgradeStatements(int oldVersion, int newVersion) {
  final out = <String>[for (final t in kSyncTables) ...tableDdl(t)];
  if (oldVersion < 3 && newVersion >= 3) {
    out
      ..add('ALTER TABLE routines ADD COLUMN $kRoutinesAnchorColumn TEXT')
      ..add('ALTER TABLE routines ADD COLUMN $kRoutinesAnchorSideColumn TEXT');
  }
  if (oldVersion < 9 && newVersion >= 9) out.addAll(syncStateDdl());
  out
    ..add(_anchorIndexDdl)
    ..add(kSyncMetaDdl);
  if ((oldVersion < 2 && newVersion >= 2) || (oldVersion < 4 && newVersion >= 4) || (oldVersion < 5 && newVersion >= 5) || (oldVersion < 6 && newVersion >= 6) || (oldVersion < 7 && newVersion >= 7) || (oldVersion < 8 && newVersion >= 8) || (oldVersion < 9 && newVersion >= 9)) {
    // phase 3 (v2) / phase 4 (v4) / round E (v5): rows cached by an older build lack the new columns -> full re-pull on the next sync
    out.add('DELETE FROM sync_meta');
  }
  return out;
}

/// True when [upgradeStatements] added the anchor columns and they must be backfilled from the json.
bool needsAnchorBackfill(int oldVersion, int newVersion) => oldVersion < 3 && newVersion >= 3;
