// OWNER: Member 4. Pure-Dart sync algorithm (contracts/sync_protocol.md). No Flutter / Supabase imports so it is
// fully unit-testable with a fake server (see test/core/sync_core_test.dart).
import '../../shared/entity.dart';
import '../../shared/registry.dart';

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

/// Thrown at the end of a run when some tables/rows failed for a non-network reason.
class SyncPartialFailure implements Exception {
  SyncPartialFailure(this.errors);
  final List<String> errors;
  @override
  String toString() => 'SyncPartialFailure(${errors.join('; ')})';
}

abstract class SyncRemote {
  /// `upsert(onConflict: id)`; returns the rows as stored by the server (server-set `updated_at`).
  Future<List<Map<String, dynamic>>> upsertRows(String table, List<Map<String, dynamic>> rows);

  /// Rows with `updated_at >= since` (all rows when [since] is null), ordered by (updated_at, id), at most [limit].
  Future<List<Map<String, dynamic>>> fetchSince(String table, String? since, {required int limit});
}

abstract class SyncStore {
  /// Rows with dirty=1 (including soft-deleted ones), oldest first.
  Future<List<Map<String, dynamic>>> dirtyRows(String table);

  /// After a successful push: store [serverRow] and clear dirty **only if** the local row still has
  /// `updated_at == pushedUpdatedAt` (nobody edited it meanwhile). Returns whether it was cleaned.
  Future<bool> markPushed(String table, String id, String pushedUpdatedAt, Map<String, dynamic> serverRow);

  /// Merge a remote row atomically using [decideRemote]. Returns true ONLY if the stored row really changed: a remote
  /// row identical to the clean local one writes nothing and returns false (nothing must be recomputed because of it).
  Future<bool> applyRemote(String table, Map<String, dynamic> remoteRow);

  Future<String?> lastPulledAt(String table);
  Future<void> setLastPulledAt(String table, String value);
}

/// Pull conflict rule: a dirty local row that is strictly newer than the remote one wins; otherwise remote wins.
bool shouldKeepLocal({required bool localDirty, required DateTime localUpdatedAt, required DateTime remoteUpdatedAt}) =>
    localDirty && localUpdatedAt.isAfter(remoteUpdatedAt);

enum RemoteDecision { keepLocal, unchanged, write }

/// What to do with a pulled row. [local] = the stored row (null = none), [localDirty] = it has unsent edits.
/// The pull window includes the boundary timestamp, so the newest rows come back on every pull: when they equal the
/// clean local copy they must not count as a change.
RemoteDecision decideRemote({required Map<String, dynamic>? local, required bool localDirty, required Map<String, dynamic> remote}) {
  if (local == null) return RemoteDecision.write;
  if (shouldKeepLocal(localDirty: localDirty, localUpdatedAt: DateTime.parse(local['updated_at'] as String), remoteUpdatedAt: DateTime.parse(remote['updated_at'] as String))) {
    return RemoteDecision.keepLocal;
  }
  if (!localDirty && sameJson(local, remote)) return RemoteDecision.unchanged;
  return RemoteDecision.write;
}

/// Deep equality of two decoded JSON values (map key order does not matter).
bool sameJson(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (!b.containsKey(k) || !sameJson(a[k], b[k])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!sameJson(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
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
    final dirty = await store.dirtyRows(table);
    if (dirty.isEmpty) return 0;
    var cleaned = 0;
    for (var i = 0; i < dirty.length; i += pushBatchSize) {
      final batch = dirty.sublist(i, i + pushBatchSize > dirty.length ? dirty.length : i + pushBatchSize);
      try {
        cleaned += await _pushBatch(table, batch);
      } on SyncRemoteException {
        // One bad row must not block the others: retry row by row; failures stay dirty.
        String? firstError;
        for (final row in batch) {
          try {
            cleaned += await _pushBatch(table, [row]);
          } on SyncRemoteException catch (e) {
            firstError ??= e.message;
          }
        }
        if (firstError != null) throw SyncRemoteException(table, firstError);
      }
    }
    return cleaned;
  }

  Future<int> _pushBatch(String table, List<Map<String, dynamic>> batch) async {
    final payload = [for (final r in batch) canonical(table, r)];
    final returned = await remote.upsertRows(table, payload);
    final byId = {for (final r in returned) r['id'] as String: r};
    var cleaned = 0;
    for (final sent in payload) {
      final id = sent['id'] as String;
      final server = byId[id];
      if (server == null) continue; // not acknowledged: stays dirty
      final ok = await store.markPushed(table, id, sent['updated_at'] as String, canonical(table, server));
      if (ok) cleaned++;
    }
    return cleaned;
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
        final row = canonical(table, raw);
        if (await store.applyRemote(table, row)) {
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
