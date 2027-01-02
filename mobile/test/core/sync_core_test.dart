// OWNER: Member 4. Sync algorithm tests with a fake server and an in-memory store
// (conflicts, soft delete, no dirty-row loss, FK table order, offline, pagination).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/sync/sync_core.dart';
import 'package:yawmi/core/sync/sync_reliability.dart';
import 'package:yawmi/core/sync/sync_v2.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/registry.dart';

String _ts(DateTime d) => d.toUtc().toIso8601String();
String _srv(DateTime d) => _ts(d).replaceFirst('Z', '+00:00'); // Postgres-style offset

/// In-memory SyncStore with the same semantics as the SQLite one.
class MemoryStore implements SyncStore {
  final Map<String, Map<String, SyncRowState>> t = {for (final x in kSyncTables) x: {}};
  final Map<String, String> cursors = {};
  int _edits = 0;

  /// A local edit (`dirty: true`), or a row as already synced at `rev`.
  void putLocal(String table, Map<String, dynamic> json, {bool dirty = true, int rev = 1}) {
    final id = json['id'] as String;
    t[table]![id] = dirty ? edit(t[table]![id], Map.of(json), 'w${++_edits}') : cleanState({...json, 'rev': rev});
  }

  Map<String, dynamic>? row(String table, String id) => t[table]![id]?.data;
  SyncRowState state(String table, String id) => t[table]![id]!;
  bool isDirty(String table, String id) => t[table]![id]!.dirty;

  @override
  Future<List<String>> dirtyIds(String table) async => [for (final e in t[table]!.entries) if (e.value.dirty) e.key];

  /// How many times a visible change was really written.
  int applied = 0;

  @override
  Future<void> updateRow(String table, String id, SyncRowState? Function(SyncRowState? current) change) async {
    final current = t[table]![id];
    final next = change(current);
    if (next == null) return;
    if (!sameVisible(current, next)) applied++;
    t[table]![id] = next;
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

  /// The next write is stored, then the answer is lost.
  bool loseReply = false;
  DateTime clock = DateTime.utc(2026, 11, 13, 12);
  DateTime tick() => clock = clock.add(const Duration(seconds: 1));

  /// Server-side write by another v2 client (e.g. the web app): server-set updated_at, rev and a new write id.
  Map<String, dynamic> serverWrite(String table, Map<String, dynamic> json, {DateTime? at}) {
    final old = tables[table]![json['id']];
    final rev = old == null ? 1 : (old['rev'] as int) + 1;
    final row = {...json, 'updated_at': _srv(at ?? tick()), 'rev': rev, 'write_id': 'web-${json['id']}-$rev'};
    tables[table]![row['id'] as String] = row;
    return row;
  }

  @override
  Future<List<Map<String, dynamic>>> upsertRows(String table, List<Map<String, dynamic>> rows) async {
    if (offline) throw SyncOfflineException('no network');
    if (authFails) throw SyncAuthException(table);
    upsertOrder.add(table);
    if (onUpsert != null) await onUpsert!(table, rows);
    // one statement: one bad or stale row refuses the whole batch
    for (final r in rows) {
      if (rejectIds.contains(r['id'])) throw SyncRemoteException(table, 'rejected ${r['id']}');
      expectNoServerOnlyColumns(r);
      final old = tables[table]![r['id']];
      final base = r['base_rev'];
      if (old != null && base != null && r['write_id'] != old['write_id'] && base != old['rev']) {
        throw SyncConflictException(table, 'PT409 sync_conflict');
      }
    }
    final out = <Map<String, dynamic>>[];
    for (final r in rows) {
      final id = r['id'] as String;
      final old = tables[table]![id];
      final Map<String, dynamic> stored;
      if (old != null && r['base_rev'] != null && r['write_id'] == old['write_id']) {
        stored = old; // this very write is already stored
      } else {
        // trigger sets updated_at on UPDATE only; INSERT keeps the client's value
        stored = {
          ...r,
          'updated_at': old == null ? r['updated_at'] : _srv(tick()),
          'user_id': 'u1',
          'rev': old == null ? 1 : (old['rev'] as int) + 1,
        };
        stored.remove('base_rev');
        tables[table]![id] = stored;
      }
      out.add({...stored, if (table == 'ideas') 'search': "'x':1"});
    }
    if (loseReply) {
      loseReply = false;
      throw SyncOfflineException('reply lost');
    }
    return out;
  }

  @override
  Future<Map<String, dynamic>?> fetchById(String table, String id) async {
    if (offline) throw SyncOfflineException('no network');
    final r = tables[table]![id];
    return r == null ? null : {...r};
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

    /// Synced row 'g1', then an edit on the phone and a different one on the web.
    Future<void> bothEdit({required DateTime phoneAt}) async {
      fresh();
      store.putLocal('goals', _goal('v1', id: 'g1', updatedAt: local0));
      await core.run();
      server.serverWrite('goals', {...server.tables['goals']!['g1']!, 'title': 'web'});
      store.putLocal('goals', {...store.row('goals', 'g1')!, 'title': 'phone', 'updated_at': _ts(phoneAt)});
    }

    test('two edits of one row are a conflict whatever the clocks say: neither is lost', () async {
      for (final phoneAt in [DateTime.utc(2020, 1, 1), DateTime.utc(2030, 1, 1)]) {
        await bothEdit(phoneAt: phoneAt);
        await core.run();
        expect(store.row('goals', 'g1')!['title'], 'phone');
        expect(store.isDirty('goals', 'g1'), true);
        expect(store.state('goals', 'g1').conflict!['title'], 'web');
        expect(server.tables['goals']!['g1']!['title'], 'web');
      }
    });

    test('a pull before the push also keeps both', () async {
      await bothEdit(phoneAt: local0);
      expect(await core.pullTable('goals'), 1);
      expect(store.row('goals', 'g1')!['title'], 'phone');
      expect(store.state('goals', 'g1').conflict!['title'], 'web');
      expect(await core.pullTable('goals'), 0); // the same conflict again is not a change
    });

    test('a conflicted row is not sent again', () async {
      await bothEdit(phoneAt: local0);
      await core.run();
      final sends = server.upsertOrder.length;
      await core.run();
      expect(server.upsertOrder.length, sends);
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

    test('two devices converge when their edits are not concurrent', () async {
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

  });

  group('round R', () {
    test('lost reply: the same write is sent again and accepted once', () async {
      fresh();
      store.putLocal('goals', _goal('x', id: 'g1', updatedAt: local0));
      server.loseReply = true;
      await expectLater(core.run(), throwsA(isA<SyncOfflineException>()));
      expect(store.isDirty('goals', 'g1'), true);
      expect(store.state('goals', 'g1').sent, isNotEmpty); // recorded before the request left
      await core.run();
      expect(store.isDirty('goals', 'g1'), false);
      expect(server.tables['goals']!['g1']!['rev'], 1);
    });

    test('lost reply, then another edit: no conflict, the newer edit arrives in the same run', () async {
      fresh();
      store.putLocal('goals', _goal('x', id: 'g1', updatedAt: local0));
      server.loseReply = true;
      await expectLater(core.run(), throwsA(isA<SyncOfflineException>()));
      store.putLocal('goals', {...store.row('goals', 'g1')!, 'title': 'y'});
      await core.run();
      expect(server.tables['goals']!['g1']!['title'], 'y');
      expect(store.state('goals', 'g1').conflict, null);
      expect(store.isDirty('goals', 'g1'), false);
    });

    test('an edit during the push is sent next time, on the new rev', () async {
      fresh();
      store.putLocal('goals', _goal('v1', id: 'g1', updatedAt: local0));
      server.onUpsert = (table, rows) async {
        server.onUpsert = null;
        store.putLocal('goals', {...store.row('goals', 'g1')!, 'title': 'v2'});
      };
      await core.run();
      expect(store.isDirty('goals', 'g1'), true);
      expect(store.state('goals', 'g1').baseRev, 1);
      await core.run();
      expect(server.tables['goals']!['g1']!['title'], 'v2');
      expect(server.tables['goals']!['g1']!['rev'], 2);
      expect(store.state('goals', 'g1').conflict, null);
    });

    test('one conflicted row inside a batch does not stop the others', () async {
      fresh();
      for (final id in ['g1', 'g2', 'g3']) {
        store.putLocal('goals', _goal('v1', id: id, updatedAt: local0));
      }
      await core.run();
      server.serverWrite('goals', {...server.tables['goals']!['g2']!, 'title': 'web'});
      for (final id in ['g1', 'g2', 'g3']) {
        store.putLocal('goals', {...store.row('goals', id)!, 'title': 'phone'});
      }
      final report = await core.run(); // a conflict is not an error
      expect(report.errors, isEmpty);
      expect(server.tables['goals']!['g1']!['title'], 'phone');
      expect(server.tables['goals']!['g3']!['title'], 'phone');
      expect(server.tables['goals']!['g2']!['title'], 'web');
      expect(store.isDirty('goals', 'g2'), true);
      expect(store.state('goals', 'g2').conflict, isNotNull);
    });

    test('prayer_cache has no version columns: none are sent', () async {
      fresh();
      Map<String, dynamic>? sent;
      server.onUpsert = (table, rows) async => sent = rows.first;
      final day = PrayerDay.fromJson({
        'id': 'p1', 'date': '2026-12-27', 'latitude': 24.7, 'longitude': 46.7, 'method': 4, //
        'fajr': '05:00', 'sunrise': '06:20', 'dhuhr': '12:00', 'asr': '15:00', 'maghrib': '17:30', 'isha': '19:00',
        'updated_at': _ts(local0), 'created_at': _ts(local0),
      });
      store.putLocal('prayer_cache', day.toJson());
      await core.run();
      expect(sent!.containsKey('base_rev') || sent!.containsKey('write_id'), false);
      expect(store.isDirty('prayer_cache', 'p1'), false);
    });
  });

  group('auth failures (round E)', () {
    test('an auth failure aborts the run (it is not a per-table error) and keeps every row dirty', () async {
      fresh();
      store.putLocal('goals', _goal('قراءة', id: 'g1', updatedAt: local0));
      server.authFails = true;
      await expectLater(core.run(), throwsA(isA<SyncAuthException>()));
      expect(await store.dirtyIds('goals'), isNotEmpty);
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
