// OWNER: Member 4. Pure-Dart sync algorithm (contracts/sync_protocol.md). No Flutter / Supabase imports so it is
// fully unit-testable with a fake server (see test/core/sync_core_test.dart).
import '../../shared/entity.dart';
import '../../shared/registry.dart';
import 'sync_v2.dart';

export 'sync_v2.dart' show SyncRowState, sameJson;

/// Tables without the version columns of migration 0017: a cache, where the server row simply wins.
const Set<String> kUnversionedTables = {'prayer_cache'};

enum SyncStatus { idle, syncing, offline, error }

/// Thrown by a [SyncRemote] when the network is unreachable (=> status `offline`, nothing is lost).
class SyncOfflineException implements Exception {
  SyncOfflineException([this.cause]);
  final Object? cause;
  @override
  String toString() => 'SyncOfflineException($cause)';
}

/// The server did not accept the session (expired / invalid JWT, 401). The engine refreshes the session once and retries once.
class SyncAuthException implements Exception {
  SyncAuthException(this.table, [this.message = '']);
  final String table;
  final String message;
  @override
  String toString() => 'SyncAuthException($table)';
}

/// Any other remote failure (RLS, constraint, server error...).
class SyncRemoteException implements Exception {
  SyncRemoteException(this.table, this.message);
  final String table;
  final String message;
  @override
  String toString() => 'SyncRemoteException($table): $message';
}

/// The server refused a write made on an older version of the row (`PT409` / `sync_conflict`).
class SyncConflictException extends SyncRemoteException {
  SyncConflictException(super.table, super.message);
}

/// Thrown at the end of a run when some tables/rows failed for a non-network reason.
class SyncPartialFailure implements Exception {
  SyncPartialFailure(this.errors);
  final List<String> errors;
  @override
  String toString() => 'SyncPartialFailure(${errors.join('; ')})';
}

abstract class SyncRemote {
  /// `upsert(onConflict: id)`; returns the rows as stored by the server (server-set `updated_at`, `rev`).
  Future<List<Map<String, dynamic>>> upsertRows(String table, List<Map<String, dynamic>> rows);

  /// The row with this id, or null. Used after a refused push.
  Future<Map<String, dynamic>?> fetchById(String table, String id);

  /// Rows with `updated_at >= since` (all rows when [since] is null), ordered by (updated_at, id), at most [limit].
  Future<List<Map<String, dynamic>>> fetchSince(String table, String? since, {required int limit});
}

abstract class SyncStore {
  /// Ids of the rows with dirty=1 (including soft-deleted and conflicted ones), oldest first.
  Future<List<String>> dirtyIds(String table);

  /// Atomic read-modify-write of one row. [change] gets the stored state (null = no row) and returns the state to
  /// store, or null to leave the row as it is. A row is never deleted here.
  Future<void> updateRow(String table, String id, SyncRowState? Function(SyncRowState? current) change);

  Future<String?> lastPulledAt(String table);
  Future<void> setLastPulledAt(String table, String value);
}

/// Normalises a timestamp string to UTC ISO-8601 (stable for comparisons and for PostgREST filters).
String normalizeTs(String s) => DateTime.parse(s).toUtc().toIso8601String();

class SyncReport {
  int pushed = 0;
  int pulled = 0;
  final List<String> errors = [];

  /// Tables whose stored rows really changed in this run (rows cleaned after a push, or written by a pull).
  /// Only these tables may cause a recomputation.
  final Set<String> changedTables = {};
  @override
  String toString() => 'SyncReport(pushed: $pushed, pulled: $pulled, changed: $changedTables, errors: $errors)';
}

/// One row on its way to the server.
class _Outgoing {
  _Outgoing(this.id, this.writeId, this.row);
  final String id;
  final String? writeId;
  final Map<String, dynamic> row;
}

class SyncCore {
  SyncCore({
    required this.store,
    required this.remote,
    this.tables = kSyncTables,
    Map<String, Entity Function(Map<String, dynamic>)>? factories,
    this.pushBatchSize = 100,
    this.pageSize = 500,
  }) : factories = factories ?? kEntityFactories;

  final SyncStore store;
  final SyncRemote remote;
  final List<String> tables; // FK order
  final Map<String, Entity Function(Map<String, dynamic>)> factories;
  final int pushBatchSize;
  final int pageSize;

  /// Tables a pull really wrote rows to, kept until the reader removes them. Unlike [SyncReport.changedTables] it
  /// leaves out pushes, and it survives a run that ends with an error.
  final Set<String> pulledTables = {};

  /// Canonical row for a table: only the contract's columns (drops server-only ones such as `ideas.search`).
  Map<String, dynamic> canonical(String table, Map<String, dynamic> row) => factories[table]!(row).toJson();

  /// Full cycle: push every table (FK order), then pull every table. Network failure aborts with
  /// [SyncOfflineException]; other failures are collected and thrown as [SyncPartialFailure] at the end.
  Future<SyncReport> run() async {
    final report = SyncReport();
    for (final t in tables) {
      await _guarded(report, t, () async {
        final n = await pushTable(t);
        report.pushed += n;
        if (n > 0) report.changedTables.add(t);
      });
    }
    for (final t in tables) {
      await _guarded(report, t, () async {
        final n = await pullTable(t);
        report.pulled += n;
        if (n > 0) report.changedTables.add(t);
      });
    }
    if (report.errors.isNotEmpty) throw SyncPartialFailure(report.errors);
    return report;
  }

  Future<void> _guarded(SyncReport r, String table, Future<void> Function() f) async {
    try {
      await f();
    } on SyncOfflineException {
      rethrow;
    } on SyncAuthException {
      rethrow; // the whole run is repeated after one session refresh
    } on SyncRemoteException catch (e) {
      r.errors.add(e.toString());
    }
  }

  /// Pushes dirty rows of [table]. Returns the number of rows cleaned.
  Future<int> pushTable(String table) async {
    final ids = await store.dirtyIds(table);
    var cleaned = 0;
    String? firstError;
    for (var i = 0; i < ids.length; i += pushBatchSize) {
      final batch = <_Outgoing>[];
      for (final id in ids.sublist(i, i + pushBatchSize > ids.length ? ids.length : i + pushBatchSize)) {
        final out = await _prepare(table, id);
        if (out != null) batch.add(out);
      }
      if (batch.isEmpty) continue;
      try {
        cleaned += await _send(table, batch);
      } on SyncRemoteException {
        // One refused or bad row must not block the others: resend row by row; failures stay dirty.
        for (final out in batch) {
          try {
            cleaned += await _sendOne(table, out);
          } on SyncRemoteException catch (e) {
            firstError ??= e.message;
          }
        }
      }
    }
    if (firstError != null) throw SyncRemoteException(table, firstError);
    return cleaned;
  }

  /// Marks the row as sent, BEFORE the request leaves, and returns what to send (null = nothing may be sent).
  Future<_Outgoing?> _prepare(String table, String id) async {
    _Outgoing? out;
    await store.updateRow(table, id, (s) {
      final p = payload(s);
      if (s == null || p == null) return null;
      final row = canonical(table, s.data);
      if (!kUnversionedTables.contains(table)) {
        row['base_rev'] = p['base_rev'];
        row['write_id'] = p['write_id'];
      }
      out = _Outgoing(id, s.writeId, row);
      return markSent(s);
    });
    return out;
  }

  Future<int> _send(String table, List<_Outgoing> batch) async {
    final returned = await remote.upsertRows(table, [for (final o in batch) o.row]);
    final byId = {for (final r in returned) r['id'] as String: r};
    var cleaned = 0;
    for (final out in batch) {
      final raw = byId[out.id];
      if (raw == null) continue; // not acknowledged: stays dirty
      final server = _remoteRow(table, raw);
      await store.updateRow(table, out.id, (s) {
        if (s == null || !s.dirty) return null; // signed out, or already settled by a pull
        final rev = server['rev'] as int?;
        final base = s.baseRev;
        if (rev != null && base != null && rev < base) return null; // an older answer
        final next = afterPush(s, out.writeId, server);
        if (!next.dirty) cleaned++;
        return next;
      });
    }
    return cleaned;
  }

  /// One row. A refused write is merged with the server row; if that leaves no conflict (an earlier write of this
  /// device had arrived), it is sent once more.
  Future<int> _sendOne(String table, _Outgoing out) async {
    try {
      return await _send(table, [out]);
    } on SyncConflictException {
      await _mergeRefused(table, out.id);
    }
    final again = await _prepare(table, out.id);
    if (again == null) return 0;
    try {
      return await _send(table, [again]);
    } on SyncConflictException {
      await _mergeRefused(table, out.id); // it changed again: the next run continues
      return 0;
    }
  }

  Future<void> _mergeRefused(String table, String id) async {
    final raw = await remote.fetchById(table, id);
    if (raw == null) throw SyncRemoteException(table, 'PT409 the refused row could not be read');
    await _merge(table, _remoteRow(table, raw));
  }

  /// The canonical server row, plus the two version fields that [canonical] drops.
  Map<String, dynamic> _remoteRow(String table, Map<String, dynamic> raw) {
    final row = canonical(table, raw);
    row['updated_at'] = normalizeTs(row['updated_at'] as String);
    if (!kUnversionedTables.contains(table)) {
      row['rev'] = (raw['rev'] as num).toInt();
      row['write_id'] = raw['write_id'];
    }
    return row;
  }

  /// Applies one server row. Returns true only if something visible changed.
  Future<bool> _merge(String table, Map<String, dynamic> row) async {
    var changed = false;
    await store.updateRow(table, row['id'] as String, (s) {
      final next = kUnversionedTables.contains(table) ? cleanState(row) : onPull(s, row);
      changed = !sameVisible(s, next);
      return next;
    });
    return changed;
  }

  /// Pulls rows changed since the stored cursor and merges them. Returns the number of rows that really changed locally.
  Future<int> pullTable(String table) async {
    var since = await store.lastPulledAt(table);
    var limit = pageSize;
    var seen = <String>{}; // ids already applied whose updated_at == since
    var written = 0;
    String? newest;

    while (true) {
      final rows = await remote.fetchSince(table, since, limit: limit);
      for (final raw in rows) {
        final ts = normalizeTs(raw['updated_at'] as String);
        final id = raw['id'] as String;
        if (ts == since && seen.contains(id)) continue; // boundary row already applied
        if (await _merge(table, _remoteRow(table, raw))) {
          written++;
          pulledTables.add(table);
        }
      }
      if (rows.isEmpty) break;
      final lastTs = normalizeTs(rows.last['updated_at'] as String);
      newest = lastTs;
      if (rows.length < limit) break; // last page

      if (lastTs != since) {
        since = lastTs;
        seen = {
          for (final r in rows)
            if (normalizeTs(r['updated_at'] as String) == lastTs) r['id'] as String,
        };
      } else {
        // Whole page shares one timestamp (bulk upsert): widen the window instead of skipping rows.
        seen.addAll([for (final r in rows) r['id'] as String]);
        limit *= 2;
        if (limit > 100000) {
          throw SyncRemoteException(table, 'too many rows share one updated_at');
        }
      }
    }
    if (newest != null) await store.setLastPulledAt(table, newest);
    return written;
  }
}
