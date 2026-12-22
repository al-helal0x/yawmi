// OWNER: Member 4. Local SQLite database (sqflite).
//
// One table per entity: `id` (PK), `json` (the full row exactly as the contract's toJson()), plus the columns
// the sync engine needs: `updated_at`, `deleted_at`, `dirty`. A `sync_meta` table keeps the pull cursor per table.
// Implements [SyncStore] so the pure-Dart [SyncCore] can run on top of it.
import 'dart:async';
import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../shared/registry.dart';
import '../sync/sync_core.dart';
import 'local_schema.dart';

class LocalDatabase implements SyncStore {
  LocalDatabase._(this._db);
  final Database _db;

  final StreamController<String> _changes = StreamController<String>.broadcast();
  final StreamController<String> _localWrites = StreamController<String>.broadcast();

  /// Emits the table name after ANY change (local write, push result, pulled row).
  Stream<String> get changes => _changes.stream;

  /// Emits the table name after a LOCAL write only (the sync engine debounces on this).
  Stream<String> get localWrites => _localWrites.stream;

  static Future<LocalDatabase> open({String? path}) async {
    final dbPath = path ?? p.join(await getDatabasesPath(), 'yawmi.db');
    final db = await openDatabase(
      dbPath,
      version: kLocalDbVersion,
      onCreate: (db, version) async {
        for (final sql in createStatements()) {
          await db.execute(sql);
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Migrations live in local_schema.dart (pure, unit-tested). Rows are never dropped.
        for (final sql in upgradeStatements(oldVersion, newVersion)) {
          await db.execute(sql);
        }
        if (needsAnchorBackfill(oldVersion, newVersion)) {
          // v3: fill the new anchor columns of the routines already stored (their json has the values)
          final rows = await db.query('routines', columns: ['id', 'json']);
          for (final r in rows) {
            final a = anchorColumnsOf(jsonDecode(r['json'] as String) as Map<String, dynamic>);
            if (a.anchorId == null) continue;
            await db.update('routines', {kRoutinesAnchorColumn: a.anchorId, kRoutinesAnchorSideColumn: a.side}, where: 'id = ?', whereArgs: [r['id']]);
          }
        }
      },
    );
    return LocalDatabase._(db);
  }

  static Map<String, dynamic> _decode(Map<String, Object?> row) => Map<String, dynamic>.from(jsonDecode(row['json'] as String) as Map);

  static Map<String, Object?> _values(String table, Map<String, dynamic> json, {required bool dirty}) {
    final v = <String, Object?>{
      'id': json['id'] as String,
      'json': jsonEncode(json),
      'updated_at': json['updated_at'] as String,
      'deleted_at': json['deleted_at'] as String?,
      'dirty': dirty ? 1 : 0,
    };
    if (table == 'routines') {
      final a = anchorColumnsOf(json);
      v[kRoutinesAnchorColumn] = a.anchorId;
      v[kRoutinesAnchorSideColumn] = a.side;
    }
    return v;
  }

  /// Update-then-insert keeps `rowid` stable (insertion order) and avoids `ON CONFLICT` (needs SQLite >= 3.24).
  static Future<void> _write(DatabaseExecutor ex, String table, Map<String, Object?> values) async {
    final n = await ex.update('"$table"', values, where: 'id = ?', whereArgs: [values['id']]);
    if (n == 0) await ex.insert('"$table"', values);
  }

  // ---- reads used by SqliteRepo ----

  Future<Map<String, dynamic>?> getRow(String table, String id) async {
    final r = await _db.query('"$table"', where: 'id = ?', whereArgs: [id], limit: 1);
    return r.isEmpty ? null : _decode(r.first);
  }

  /// Live (not soft-deleted) rows in insertion order.
  Future<List<Map<String, dynamic>>> liveRows(String table) async {
    final r = await _db.query('"$table"', where: 'deleted_at IS NULL', orderBy: 'rowid ASC');
    return [for (final x in r) _decode(x)];
  }

  /// Live trip legs (rule T) of the routine [anchorId], via the indexed `anchor_routine_id` column.
  Future<List<Map<String, dynamic>>> legRows(String anchorId) async {
    final r = await _db.query('routines', where: '$kRoutinesAnchorColumn = ? AND deleted_at IS NULL', whereArgs: [anchorId], orderBy: 'rowid ASC');
    return [for (final x in r) _decode(x)];
  }

  /// ALL rows including soft-deleted ones (backup export / import merge), insertion order.
  Future<List<Map<String, dynamic>>> allRows(String table) async {
    final r = await _db.query('"$table"', orderBy: 'rowid ASC');
    return [for (final x in r) _decode(x)];
  }

  // ---- local writes ----

  /// Writes [json] (must contain id + updated_at) and marks it dirty.
  Future<void> putLocal(String table, Map<String, dynamic> json) async {
    final normalised = {...json, 'updated_at': normalizeTs(json['updated_at'] as String)};
    await _write(_db, table, _values(table, normalised, dirty: true));
    _changes.add(table);
    _localWrites.add(table);
  }

  Future<int> dirtyCount() async {
    var n = 0;
    for (final t in kSyncTables) {
      final r = await _db.rawQuery('SELECT COUNT(*) AS c FROM "$t" WHERE dirty = 1');
      n += (r.first['c'] as int?) ?? 0;
    }
    return n;
  }

  /// Removes everything (sign-out, so another account never sees this data).
  Future<void> clearAll() async {
    await _db.transaction((txn) async {
      for (final t in kSyncTables) {
        await txn.delete('"$t"');
      }
      await txn.delete('sync_meta');
    });
    for (final t in kSyncTables) {
      _changes.add(t);
    }
  }

  Future<void> close() async {
    await _db.close();
  }

  // ---- SyncStore ----

  @override
  Future<List<Map<String, dynamic>>> dirtyRows(String table) async {
    final r = await _db.query('"$table"', where: 'dirty = 1', orderBy: 'updated_at ASC');
    return [for (final x in r) _decode(x)];
  }

  /// Rows waiting to be sent, per table (only tables with at least one).
  Future<Map<String, int>> dirtyCounts() async {
    final out = <String, int>{};
    for (final t in kSyncTables) {
      final r = await _db.rawQuery('SELECT COUNT(*) AS n FROM "$t" WHERE dirty = 1');
      final n = (r.first['n'] as int?) ?? 0;
      if (n > 0) out[t] = n;
    }
    return out;
  }

  @override
  Future<bool> markPushed(String table, String id, String pushedUpdatedAt, Map<String, dynamic> serverRow) async {
    final server = {...serverRow, 'updated_at': normalizeTs(serverRow['updated_at'] as String)};
    final n = await _db.update(
      '"$table"',
      _values(table, server, dirty: false),
      // only if the row was not edited since it was read for pushing
      where: 'id = ? AND dirty = 1 AND updated_at = ?',
      whereArgs: [id, normalizeTs(pushedUpdatedAt)],
    );
    if (n > 0) _changes.add(table);
    return n > 0;
  }

  @override
  Future<bool> applyRemote(String table, Map<String, dynamic> remoteRow) async {
    final remote = {...remoteRow, 'updated_at': normalizeTs(remoteRow['updated_at'] as String)};
    final written = await _db.transaction<bool>((txn) async {
      final r = await txn.query('"$table"', columns: ['json', 'dirty'], where: 'id = ?', whereArgs: [remote['id']], limit: 1);
      final decision = decideRemote(
        local: r.isEmpty ? null : _decode(r.first),
        localDirty: r.isNotEmpty && (r.first['dirty'] as int) == 1,
        remote: remote,
      );
      if (decision != RemoteDecision.write) return false; // kept local, or identical: nothing changes, nothing is announced
      await _write(txn, table, _values(table, remote, dirty: false));
      return true;
    });
    if (written) _changes.add(table);
    return written;
  }

  @override
  Future<String?> lastPulledAt(String table) async {
    final r = await _db.query('sync_meta', where: 'table_name = ?', whereArgs: [table], limit: 1);
    return r.isEmpty ? null : r.first['last_pulled_at'] as String?;
  }

  @override
  Future<void> setLastPulledAt(String table, String value) async {
    await _db.insert('sync_meta', {'table_name': table, 'last_pulled_at': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
