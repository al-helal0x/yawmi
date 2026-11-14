// OWNER: Member 4. SQLite-backed Repo<T> (see shared/repo.dart).
//  * upsert: bumps updated_at locally and marks the row dirty (picked up by the sync engine).
//  * softDelete: sets deleted_at (never a real DELETE).
//  * list/watch/get hide soft-deleted rows; watch() emits after every change to the table
//    (local writes AND rows applied by the sync engine).
import 'dart:async';

import '../../shared/entity.dart';
import '../../shared/repo.dart';
import 'local_database.dart';

class SqliteRepo<T extends Entity> implements Repo<T> {
  SqliteRepo(this._db, this._table, this._fromJson);

  final LocalDatabase _db;
  final String _table;
  final T Function(Map<String, dynamic>) _fromJson;

  @override
  Future<List<T>> list() async => [for (final j in await _db.liveRows(_table)) _fromJson(j)];

  @override
  Stream<List<T>> watch() {
    late final StreamController<List<T>> controller;
    StreamSubscription<String>? sub;
    var seq = 0;

    Future<void> emit() async {
      final mine = ++seq;
      try {
        final rows = await list();
        // drop stale results if a newer emit started meanwhile
        if (!controller.isClosed && mine == seq) controller.add(rows);
      } catch (e, st) {
        if (!controller.isClosed) controller.addError(e, st);
      }
    }

    controller = StreamController<List<T>>(
      onListen: () {
        sub = _db.changes.where((t) => t == _table).listen((_) => emit());
        emit();
      },
      onCancel: () async {
        await sub?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<T?> get(String id) async {
    final j = await _db.getRow(_table, id);
    if (j == null || j['deleted_at'] != null) return null;
    return _fromJson(j);
  }

  @override
  Future<T> upsert(T item) async {
    final json = {...item.toJson(), 'updated_at': DateTime.now().toUtc().toIso8601String()};
    final saved = _fromJson(json);
    await _db.putLocal(_table, saved.toJson());
    return saved;
  }

  @override
  Future<void> softDelete(String id) async {
    final j = await _db.getRow(_table, id);
    if (j == null || j['deleted_at'] != null) return;
    final now = DateTime.now().toUtc().toIso8601String();
    final deleted = _fromJson({...j, 'deleted_at': now, 'updated_at': now});
    await _db.putLocal(_table, deleted.toJson());
  }
}
