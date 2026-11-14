// OWNER: Manager. Persistence contract. Features ONLY talk to repos via repoOf<T>().
// Default bootstrap registers InMemoryRepo (Member 4 replaces it with SQLite + sync).
import 'dart:async';
import 'entity.dart';

abstract class Repo<T extends Entity> {
  /// Live (non-deleted) rows.
  Future<List<T>> list();
  Stream<List<T>> watch();
  Future<T?> get(String id);
  /// Insert or update. Implementations bump updatedAt and mark the row dirty for sync.
  Future<T> upsert(T item);
  Future<void> softDelete(String id);
}

class InMemoryRepo<T extends Entity> implements Repo<T> {
  InMemoryRepo(this._fromJson);
  final T Function(Map<String, dynamic>) _fromJson;
  final Map<String, T> _rows = {};
  final _ctrl = StreamController<List<T>>.broadcast();

  List<T> get _live => _rows.values.where((e) => e.deletedAt == null).toList();
  void _emit() => _ctrl.add(_live);

  @override
  Future<List<T>> list() async => _live;
  @override
  Stream<List<T>> watch() async* {
    yield _live;
    yield* _ctrl.stream;
  }
  @override
  Future<T?> get(String id) async => _rows[id];
  @override
  Future<T> upsert(T item) async {
    final json = {...item.toJson(), 'updated_at': DateTime.now().toUtc().toIso8601String()};
    final saved = _fromJson(json);
    _rows[saved.id] = saved;
    _emit();
    return saved;
  }
  @override
  Future<void> softDelete(String id) async {
    final e = _rows[id];
    if (e == null) return;
    _rows[id] = _fromJson({...e.toJson(), 'deleted_at': DateTime.now().toUtc().toIso8601String()});
    _emit();
  }
}

class RepoRegistry {
  static final Map<Type, Object> _m = {};
  static void register<T extends Entity>(Repo<T> r) => _m[T] = r;
  static Repo<T> of<T extends Entity>() {
    final r = _m[T];
    if (r == null) throw StateError('No repo registered for $T. Did bootstrapRepos() run?');
    return r as Repo<T>;
  }
}

Repo<T> repoOf<T extends Entity>() => RepoRegistry.of<T>();
