// OWNER: Member 4. Sync algorithm tests with a fake server and an in-memory store
// (conflicts, soft delete, no dirty-row loss, FK table order, offline, pagination).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/sync/sync_core.dart';
import 'package:yawmi/core/sync/sync_reliability.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/registry.dart';

String _ts(DateTime d) => d.toUtc().toIso8601String();
String _srv(DateTime d) => _ts(d).replaceFirst('Z', '+00:00'); // Postgres-style offset

class StoreRow {
  StoreRow(this.json, {this.dirty = false});
  Map<String, dynamic> json;
  bool dirty;
}

/// In-memory SyncStore with the same merge semantics as the SQLite one.
class MemoryStore implements SyncStore {
  final Map<String, Map<String, StoreRow>> t = {for (final x in kSyncTables) x: {}};
  final Map<String, String> cursors = {};

  void putLocal(String table, Map<String, dynamic> json, {bool dirty = true}) => t[table]![json['id'] as String] = StoreRow(Map.of(json), dirty: dirty);
  Map<String, dynamic>? row(String table, String id) => t[table]![id]?.json;
  bool isDirty(String table, String id) => t[table]![id]!.dirty;

  @override
  Future<List<Map<String, dynamic>>> dirtyRows(String table) async =>
      [for (final r in t[table]!.values) if (r.dirty) Map.of(r.json)];

  @override
  Future<bool> markPushed(String table, String id, String pushedUpdatedAt, Map<String, dynamic> serverRow) async {
    final r = t[table]![id];
    if (r == null || !r.dirty || r.json['updated_at'] != pushedUpdatedAt) return false;
    t[table]![id] = StoreRow(Map.of(serverRow));
    return true;
  }

  /// How many rows were really written by `applyRemote` (identical rows are not).
  int applied = 0;

  @override
  Future<bool> applyRemote(String table, Map<String, dynamic> remote) async {
    final id = remote['id'] as String;
    final local = t[table]![id];
    if (decideRemote(local: local?.json, localDirty: local?.dirty ?? false, remote: remote) != RemoteDecision.write) return false;
    t[table]![id] = StoreRow(Map.of(remote));
    applied++;
    return true;
  }

  @override
  Future<String?> lastPulledAt(String table) async => cursors[table];
  @override
  Future<void> setLastPulledAt(String table, String value) async => cursors[table] = value;
}

class FakeServer implements SyncRemote {
  final Map<String, Map<String, Map<String, dynamic>>> tables = {for (final x in kSyncTables) x: {}};
  final List<String> upsertOrder = [];
  final Set<String> rejectIds = {};
  bool offline = false;

  /// The server does not accept the session (expired JWT): every call raises [SyncAuthException].
  bool authFails = false;
  int fetchCalls = 0;
  Future<void> Function(String table, List<Map<String, dynamic>> rows)? onUpsert;
  DateTime clock = DateTime.utc(2026, 11, 13, 12);
  DateTime tick() => clock = clock.add(const Duration(seconds: 1));

  /// Server-side write (e.g. the web app), with server-set updated_at.
  Map<String, dynamic> serverWrite(String table, Map<String, dynamic> json, {DateTime? at}) {
    final row = {...json, 'updated_at': _srv(at ?? tick())};
    tables[table]![row['id'] as String] = row;
    return row;
  }

  @override
  Future<List<Map<String, dynamic>>> upsertRows(String table, List<Map<String, dynamic>> rows) async {
    if (offline) throw SyncOfflineException('no network');
    if (authFails) throw SyncAuthException(table);
    upsertOrder.add(table);
    if (onUpsert != null) await onUpsert!(table, rows);
    for (final r in rows) {
      if (rejectIds.contains(r['id'])) throw SyncRemoteException(table, 'rejected ${r['id']}');
      expectNoServerOnlyColumns(r);
    }
    final out = <Map<String, dynamic>>[];
    for (final r in rows) {
      final id = r['id'] as String;
      final exists = tables[table]!.containsKey(id);
      // trigger sets updated_at on UPDATE only; INSERT keeps the client's value
      final stored = {...r, 'updated_at': exists ? _srv(tick()) : r['updated_at'], 'user_id': 'u1'};
      tables[table]![id] = stored;
      out.add({...stored, if (table == 'ideas') 'search': "'x':1"});
    }
    return out;
  }

  void expectNoServerOnlyColumns(Map<String, dynamic> r) {
    if (r.containsKey('search')) throw SyncRemoteException('ideas', 'cannot insert into generated column "search"');
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSince(String table, String? since, {required int limit}) async {
    if (offline) throw SyncOfflineException('no network');
    if (authFails) throw SyncAuthException(table);
    fetchCalls++;
    final rows = tables[table]!.values.where((r) => since == null || !DateTime.parse(r['updated_at'] as String).isBefore(DateTime.parse(since))).toList()
      ..sort((a, b) {
        final c = DateTime.parse(a['updated_at'] as String).compareTo(DateTime.parse(b['updated_at'] as String));
        return c != 0 ? c : (a['id'] as String).compareTo(b['id'] as String);
      });
    return [for (final r in rows.take(limit)) {...r, if (table == 'ideas') 'search': "'x':1"}];
  }
}

Map<String, dynamic> _goal(String title, {String? id, DateTime? updatedAt, DateTime? deletedAt}) {
  final j = Goal.create(title: title).toJson();
  if (id != null) j['id'] = id;
  if (updatedAt != null) j['updated_at'] = _ts(updatedAt);
  if (deletedAt != null) j['deleted_at'] = _ts(deletedAt);
  return j;
}

void main() {
  late MemoryStore store;
  late FakeServer server;
  late SyncCore core;
  setUp(() {});

  void fresh({int pageSize = 500}) {
    store = MemoryStore();
    server = FakeServer();
    core = SyncCore(store: store, remote: server, pageSize: pageSize);
  }

  final local0 = DateTime.utc(2026, 11, 13, 10);

  group('push', () {
    test('pushes dirty rows, stores the server version and clears dirty', () async {
      fresh();
      store.putLocal('goals', _goal('قراءة', id: 'g1', updatedAt: local0));
      final r = await core.run();
      expect(r.pushed, 1);
      expect(store.isDirty('goals', 'g1'), false);
      expect(server.tables['goals']!.containsKey('g1'), true);
    });

    test('tables are pushed in FK order (kSyncTables) regardless of write order', () async {
      fresh();
      store.putLocal('activities', {...Activity.create(title: 'a', startedAt: DateTime.utc(2026, 1, 1)).toJson(), 'id': 'a1'});
      store.putLocal('goals', _goal('g', id: 'g1'));
      store.putLocal('places', {...Place.create(name: 'p', latitude: 1, longitude: 2).toJson(), 'id': 'p1'});
      store.putLocal('events', {...CalEvent.create(title: 'e', startsAt: DateTime.utc(2026, 1, 1), endsAt: DateTime.utc(2026, 1, 1, 1)).toJson(), 'id': 'e1'});
      await core.run();
      final order = server.upsertOrder;
      int idx(String x) => kSyncTables.indexOf(x);
      for (var i = 1; i < order.length; i++) {
        expect(idx(order[i - 1]) < idx(order[i]), true, reason: 'order was $order');
      }
      expect(order, ['places', 'goals', 'events', 'activities']);
    });

    test('server-only columns (ideas.search) never reach the server and are stripped on pull', () async {
      fresh();
      final idea = {...Idea.create(title: 'فكرة').toJson(), 'id': 'i1', 'search': "'junk'"};
      store.putLocal('ideas', idea);
      await core.run(); // would throw SyncPartialFailure if `search` were sent
      expect(store.row('ideas', 'i1')!.containsKey('search'), false);
    });

    test('a row edited while its push is in flight is NOT marked clean (no dirty loss)', () async {
      fresh();
      store.putLocal('goals', _goal('v1', id: 'g1', updatedAt: local0));
      server.onUpsert = (table, rows) async {
        // user edits the row after it was read for pushing, before the server answers
        store.putLocal('goals', {...store.row('goals', 'g1')!, 'title': 'v2', 'updated_at': _ts(local0.add(const Duration(minutes: 1)))});
      };
      await core.pushTable('goals');
      expect(store.isDirty('goals', 'g1'), true);
      expect(store.row('goals', 'g1')!['title'], 'v2');
      server.onUpsert = null;
      await core.pushTable('goals');
      expect(store.isDirty('goals', 'g1'), false);
      expect(server.tables['goals']!['g1']!['title'], 'v2');
    });

    test('offline: run throws SyncOfflineException, rows stay dirty, a later run succeeds', () async {
      fresh();
      store.putLocal('goals', _goal('x', id: 'g1', updatedAt: local0));
      server.offline = true;
      var offline = false;
      try {
        await core.run();
      } on SyncOfflineException {
        offline = true;
      }
      expect(offline, true);
      expect(store.isDirty('goals', 'g1'), true);
      server.offline = false;
      await core.run();
      expect(store.isDirty('goals', 'g1'), false);
    });

    test('one rejected row does not block the others in the same batch', () async {
      fresh();
      store.putLocal('goals', _goal('ok1', id: 'g1', updatedAt: local0));
      store.putLocal('goals', _goal('bad', id: 'g2', updatedAt: local0));
      store.putLocal('goals', _goal('ok2', id: 'g3', updatedAt: local0));
      server.rejectIds.add('g2');
      var failed = false;
      try {
        await core.run();
      } on SyncPartialFailure {
        failed = true;
      }
      expect(failed, true);
      expect(store.isDirty('goals', 'g1'), false);
      expect(store.isDirty('goals', 'g3'), false);
      expect(store.isDirty('goals', 'g2'), true);
    });

    test('soft delete is pushed as an update with deleted_at (never a hard delete)', () async {
      fresh();
      store.putLocal('goals', _goal('x', id: 'g1', updatedAt: local0), dirty: false);
      server.serverWrite('goals', _goal('x', id: 'g1'), at: local0);
      store.putLocal('goals', {...store.row('goals', 'g1')!, 'deleted_at': _ts(local0.add(const Duration(hours: 1))), 'updated_at': _ts(local0.add(const Duration(hours: 1)))});
      await core.run();
      expect(server.tables['goals']!['g1']!['deleted_at'], isNotNull);
      expect(server.tables['goals']!.length, 1);
    });
  });

  group('pull & conflicts', () {
    test('clean local row is replaced by a newer remote row', () async {
      fresh();
      store.putLocal('goals', _goal('old', id: 'g1', updatedAt: local0), dirty: false);
      server.serverWrite('goals', _goal('from-web', id: 'g1'), at: local0.add(const Duration(minutes: 5)));
      await core.run();
      expect(store.row('goals', 'g1')!['title'], 'from-web');
      expect(store.isDirty('goals', 'g1'), false);
    });

    test('dirty local row newer than remote is kept (local wins) — and then pushed', () async {
      fresh();
      final remoteAt = local0;
      server.serverWrite('goals', _goal('remote', id: 'g1'), at: remoteAt);
      store.putLocal('goals', _goal('local-edit', id: 'g1', updatedAt: remoteAt.add(const Duration(minutes: 10))));
      // pull only (no push): local must survive
      final written = await core.pullTable('goals');
      expect(written, 0);
      expect(store.row('goals', 'g1')!['title'], 'local-edit');
      expect(store.isDirty('goals', 'g1'), true);
      // full run pushes it
      await core.run();
      expect(server.tables['goals']!['g1']!['title'], 'local-edit');
    });

    test('dirty local row older than remote loses (server wins)', () async {
      fresh();
      store.putLocal('goals', _goal('stale-local', id: 'g1', updatedAt: local0));
      server.serverWrite('goals', _goal('newer-remote', id: 'g1'), at: local0.add(const Duration(minutes: 10)));
      await core.pullTable('goals');
      expect(store.row('goals', 'g1')!['title'], 'newer-remote');
      expect(store.isDirty('goals', 'g1'), false);
    });

    test('remote soft delete arrives with deleted_at', () async {
      fresh();
      store.putLocal('goals', _goal('x', id: 'g1', updatedAt: local0), dirty: false);
      server.serverWrite('goals', _goal('x', id: 'g1', deletedAt: local0.add(const Duration(minutes: 1))), at: local0.add(const Duration(minutes: 1)));
      await core.pullTable('goals');
      expect(store.row('goals', 'g1')!['deleted_at'], isNotNull);
    });

    test('incremental pull: second run fetches nothing new and keeps the cursor', () async {
      fresh();
      server.serverWrite('goals', _goal('a', id: 'g1'));
      await core.run();
      expect(store.cursors['goals'], isNotNull);
      final cursor = store.cursors['goals'];
      final again = await core.pullTable('goals');
      expect(again <= 1, true); // boundary row may be re-applied (idempotent)
      expect(store.cursors['goals'], cursor);
      server.serverWrite('goals', _goal('b', id: 'g2'));
      await core.pullTable('goals');
      expect(store.row('goals', 'g2'), isNotNull);
    });

    test('pagination with many rows sharing one updated_at loses nothing', () async {
      fresh(pageSize: 3);
      final same = DateTime.utc(2026, 11, 13, 9);
      for (var i = 0; i < 8; i++) {
        server.serverWrite('goals', _goal('g$i', id: 'id$i'), at: same);
      }
      server.serverWrite('goals', _goal('later', id: 'z-later'), at: same.add(const Duration(minutes: 1)));
      await core.pullTable('goals');
      expect(store.t['goals']!.length, 9);
    });

    test('pagination across distinct timestamps', () async {
      fresh(pageSize: 4);
      for (var i = 0; i < 11; i++) {
        server.serverWrite('goals', _goal('g$i', id: 'id${i.toString().padLeft(2, '0')}'));
      }
      await core.pullTable('goals');
      expect(store.t['goals']!.length, 11);
    });

    test('two devices converge (last writer wins)', () async {
      fresh();
      // device A (this store) creates and syncs
      store.putLocal('goals', _goal('v1', id: 'g1', updatedAt: local0));
      await core.run();
      // web edits later
      server.serverWrite('goals', {...server.tables['goals']!['g1']!, 'title': 'web-edit'});
      await core.run();
      expect(store.row('goals', 'g1')!['title'], 'web-edit');
      // device edits again, then syncs
      store.putLocal('goals', {...store.row('goals', 'g1')!, 'title': 'phone-edit', 'updated_at': _ts(server.clock.add(const Duration(minutes: 1)))});
      await core.run();
      expect(server.tables['goals']!['g1']!['title'], 'phone-edit');
      expect(store.isDirty('goals', 'g1'), false);
    });
  });

  group('only really changed tables are announced (the background poll must not recompute pages)', () {
    test('a pull that returns rows without any change writes nothing and announces no table', () async {
      fresh();
      server.serverWrite('goals', _goal('قراءة', id: 'g1'));
      server.serverWrite('ideas', Idea.create(title: 'فكرة').toJson());
      final first = await core.run();
      expect(first.changedTables, {'goals', 'ideas'});
      final written = store.applied;

      // the pull window includes the boundary timestamp, so the newest rows come back every time
      for (var i = 0; i < 3; i++) {
        final again = await core.run();
        expect(again.changedTables, isEmpty, reason: 'poll $i');
        expect(again.pulled, 0);
      }
      expect(store.applied, written);
      expect(server.fetchCalls, greaterThan(kSyncTables.length)); // the rows really were fetched again
    });

    test('a changed row announces its own table only', () async {
      fresh();
      server.serverWrite('goals', _goal('قراءة', id: 'g1'));
      server.serverWrite('ideas', Idea.create(title: 'فكرة').toJson());
      await core.run();
      server.serverWrite('goals', _goal('قراءة القرآن', id: 'g1'));
      final r = await core.run();
      expect(r.changedTables, {'goals'});
      expect(store.row('goals', 'g1')!['title'], 'قراءة القرآن');
    });

    test('a local edit that is pushed announces its table', () async {
      fresh();
      store.putLocal('goals', _goal('قراءة', id: 'g1', updatedAt: local0));
      final r = await core.run();
      expect(r.changedTables, {'goals'});
      expect((await core.run()).changedTables, isEmpty);
    });

    test('a remote soft delete is a change; the same tombstone again is not', () async {
      fresh();
      server.serverWrite('goals', _goal('قراءة', id: 'g1'));
      await core.run();
      server.serverWrite('goals', _goal('قراءة', id: 'g1', deletedAt: DateTime.utc(2026, 11, 13, 13)));
      expect((await core.run()).changedTables, {'goals'});
      expect((await core.run()).changedTables, isEmpty);
    });

    test('decideRemote: identical clean row = unchanged, dirty or different = write, newer dirty local = keepLocal', () {
      final row = {'id': 'a', 'updated_at': '2026-11-13T12:00:00.000Z', 'x': 1, 'l': [1, 2]};
      expect(decideRemote(local: null, localDirty: false, remote: row), RemoteDecision.write);
      expect(decideRemote(local: {...row}, localDirty: false, remote: row), RemoteDecision.unchanged);
      expect(decideRemote(local: {'l': [1, 2], 'x': 1, 'updated_at': row['updated_at'], 'id': 'a'}, localDirty: false, remote: row), RemoteDecision.unchanged);
      expect(decideRemote(local: {...row, 'x': 2}, localDirty: false, remote: row), RemoteDecision.write);
      expect(decideRemote(local: {...row, 'new_column': null}, localDirty: false, remote: row), RemoteDecision.write);
      expect(decideRemote(local: {...row}, localDirty: true, remote: row), RemoteDecision.write);
      expect(decideRemote(local: {...row, 'updated_at': '2026-11-13T13:00:00.000Z'}, localDirty: true, remote: row), RemoteDecision.keepLocal);
    });
  });

  group('auth failures (round E)', () {
    test('an auth failure aborts the run (it is not a per-table error) and keeps every row dirty', () async {
      fresh();
      store.putLocal('goals', _goal('قراءة', id: 'g1', updatedAt: local0));
      server.authFails = true;
      await expectLater(core.run(), throwsA(isA<SyncAuthException>()));
      expect(await store.dirtyRows('goals'), isNotEmpty);
    });

    test('refresh once, retry once: the second run succeeds and nothing is lost', () async {
      fresh();
      store.putLocal('goals', _goal('قراءة', id: 'g1', updatedAt: local0));
      server.authFails = true;
      var refreshed = 0;
      final report = await withAuthRetry(() => core.run(), () async {
        refreshed++;
        server.authFails = false; // the new session is accepted
      });
      expect(refreshed, 1);
      expect(report.pushed, 1);
      expect(server.tables['goals']!['g1'], isNotNull);
    });

    test('the retry is made ONCE: a second auth failure is raised, never a loop', () async {
      fresh();
      server.authFails = true;
      var refreshed = 0;
      await expectLater(withAuthRetry(() => core.run(), () async => refreshed++), throwsA(isA<SyncAuthException>()));
      expect(refreshed, 1);
    });
  });
}
