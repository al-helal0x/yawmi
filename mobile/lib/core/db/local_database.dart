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

const int kLocalDbVersion = 1;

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
        for (final t in kSyncTables) {
          await _createTable(db, t);
        }
        await db.execute('CREATE TABLE IF NOT EXISTS sync_meta (table_name TEXT PRIMARY KEY, last_pulled_at TEXT)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Migrations go here (increase kLocalDbVersion). Tables are only ever added, never dropped.
        for (final t in kSyncTables) {
          await _createTable(db, t);
        }
        await db.execute('CREATE TABLE IF NOT EXISTS sync_meta (table_name TEXT PRIMARY KEY, last_pulled_at TEXT)');
      },
    );
    return LocalDatabase._(db);
  }

  static Future<void> _createTable(DatabaseExecutor db, String t) async {
    await db.execute('CREATE TABLE IF NOT EXISTS "$t" ('
        'id TEXT PRIMARY KEY, json TEXT NOT NULL, updated_at TEXT NOT NULL, '
        'deleted_at TEXT, dirty INTEGER NOT NULL DEFAULT 0)');
    await db.execute('CREATE INDEX IF NOT EXISTS "${t}_dirty_idx" ON "$t" (dirty)');
  }

  static Map<String, dynamic> _decode(Map<String, Object?> row) => Map<String, dynamic>.from(jsonDecode(row['json'] as String) as Map);

  static Map<String, Object?> _values(Map<String, dynamic> json, {required bool dirty}) => {
        'id': json['id'] as String,
        'json': jsonEncode(json),
        'updated_at': json['updated_at'] as String,
        'deleted_at': json['deleted_at'] as String?,
        'dirty': dirty ? 1 : 0,
      };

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

  /// ALL rows including soft-deleted ones (backup export / import merge), insertion order.
  Future<List<Map<String, dynamic>>> allRows(String table) async {
    final r = await _db.query('"$table"', orderBy: 'rowid ASC');
    return [for (final x in r) _decode(x)];
  }

  // ---- local writes ----

  /// Writes [json] (must contain id + updated_at) and marks it dirty.
  Future<void> putLocal(String table, Map<String, dynamic> json) async {
    final normalised = {...json, 'updated_at': normalizeTs(json['updated_at'] as String)};
    await _write(_db, table, _values(normalised, dirty: true));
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

  @override
  Future<bool> markPushed(String table, String id, String pushedUpdatedAt, Map<String, dynamic> serverRow) async {
    final server = {...serverRow, 'updated_at': normalizeTs(serverRow['updated_at'] as String)};
    final n = await _db.update(
      '"$table"',
      _values(server, dirty: false),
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
      final r = await txn.query('"$table"', columns: ['dirty', 'updated_at'], where: 'id = ?', whereArgs: [remote['id']], limit: 1);
      if (r.isNotEmpty &&
          shouldKeepLocal(
            localDirty: (r.first['dirty'] as int) == 1,
            localUpdatedAt: DateTime.parse(r.first['updated_at'] as String),
            remoteUpdatedAt: DateTime.parse(remote['updated_at'] as String),
          )) {
        return false;
      }
      await _write(txn, table, _values(remote, dirty: false));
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
