// OWNER: Member 4. The state of one row on the device (contracts/sync_v2.md §2). Pure functions: no Flutter, no storage,
// no network. Reference: tools/sync_reference.py. Vectors: contracts/test_vectors/sync_v2.json.
/// Columns that are not part of what the person wrote.
const Set<String> kSyncMetaColumns = {'rev', 'base_rev', 'write_id', 'updated_at', 'created_at', 'user_id'};

/// The two choices of [resolve].
const String kKeepMine = 'mine';
const String kKeepTheirs = 'theirs';

class SyncRowState {
  const SyncRowState({
    required this.data,
    required this.dirty,
    required this.baseRev,
    required this.writeId,
    this.sent = const [],
    this.conflict,
  });

  final Map<String, dynamic> data;
  final bool dirty;

  /// The server `rev` this edit was made on. 0 = new row, null = unknown (edited before the upgrade).
  final int? baseRev;

  /// Id of the latest local edit; null for a clean row.
  final String? writeId;

  /// Write ids that went out and were never acknowledged.
  final List<String> sent;

  /// The server row that disagrees with [data], or null.
  final Map<String, dynamic>? conflict;

  Map<String, dynamic> toJson() => {
        'data': data,
        'dirty': dirty,
        'base_rev': baseRev,
        'write_id': writeId,
        'sent': sent,
        'conflict': conflict,
      };
}

/// The row without [kSyncMetaColumns].
Map<String, dynamic> content(Map<String, dynamic> row) => {
      for (final e in row.entries)
        if (!kSyncMetaColumns.contains(e.key)) e.key: e.value,
    };

/// A row that matches the server. [data] keeps `updated_at`, `created_at` and `user_id`: the app reads them.
SyncRowState cleanState(Map<String, dynamic> remote) => SyncRowState(
      data: {
        for (final e in remote.entries)
          if (e.key != 'rev' && e.key != 'base_rev' && e.key != 'write_id') e.key: e.value,
      },
      dirty: false,
      baseRev: remote['rev'] as int?,
      writeId: null,
    );

/// A local change. [writeId] is a new UUID for every edit. A conflict stays until [resolve].
SyncRowState edit(SyncRowState? state, Map<String, dynamic> data, String writeId) {
  if (state == null) {
    return SyncRowState(data: data, dirty: true, baseRev: 0, writeId: writeId);
  }
  return SyncRowState(
    data: data,
    dirty: true,
    baseRev: state.baseRev,
    writeId: writeId,
    sent: state.sent,
    conflict: state.conflict,
  );
}

/// What is sent, or null when nothing may be sent.
Map<String, dynamic>? payload(SyncRowState? state) {
  if (state == null || !state.dirty || state.conflict != null) return null;
  return {...state.data, 'base_rev': state.baseRev, 'write_id': state.writeId};
}

/// Store the result BEFORE the request leaves, so that it survives a lost answer or a closed app.
SyncRowState markSent(SyncRowState state) {
  final w = state.writeId;
  // A row edited before the upgrade has no write id: there is nothing to remember.
  if (w == null || state.sent.contains(w)) return state;
  return SyncRowState(
    data: state.data,
    dirty: state.dirty,
    baseRev: state.baseRev,
    writeId: w,
    sent: [...state.sent, w],
    conflict: state.conflict,
  );
}

/// [server] is the row the server returned for the push of [sentWriteId].
SyncRowState afterPush(SyncRowState state, String? sentWriteId, Map<String, dynamic> server) {
  if (state.writeId == sentWriteId) return cleanState(server);
  // Edited while the push ran: the newer edit now builds on what the server stored.
  return SyncRowState(
    data: state.data,
    dirty: state.dirty,
    baseRev: server['rev'] as int?,
    writeId: state.writeId,
    conflict: state.conflict,
  );
}

/// A row read from the server: by a pull, or by id after a refused push. `updated_at` never decides anything.
SyncRowState onPull(SyncRowState? state, Map<String, dynamic> remote) {
  if (state == null) return cleanState(remote);
  final base = state.baseRev;
  final rev = remote['rev'] as int;
  if (base != null && rev < base) return state; // an older echo
  if (!state.dirty) return cleanState(remote);
  if (base != null && rev == base) return state; // nothing new on the server

  // A missing write id identifies nothing: null never matches null.
  final remoteWrite = remote['write_id'] as String?;
  final ownWrite = remoteWrite != null && remoteWrite == state.writeId;
  if (ownWrite || sameJson(content(remote), content(state.data))) return cleanState(remote);
  if (remoteWrite != null && state.sent.contains(remoteWrite)) {
    // An earlier write of this device arrived.
    return SyncRowState(
      data: state.data,
      dirty: true,
      baseRev: rev,
      writeId: state.writeId,
    );
  }
  return SyncRowState(
    data: state.data,
    dirty: true,
    baseRev: base,
    writeId: state.writeId,
    sent: state.sent,
    conflict: remote,
  );
}

/// The person's answer to a conflict. [writeId] (a new UUID) is required for [kKeepMine].
SyncRowState resolve(SyncRowState state, String choice, [String? writeId]) {
  final remote = state.conflict;
  if (remote == null) throw StateError('no conflict to resolve');
  if (choice == kKeepTheirs) return cleanState(remote);
  if (choice != kKeepMine) throw ArgumentError.value(choice, 'choice');
  if (writeId == null) throw ArgumentError.notNull('writeId');
  return SyncRowState(
    data: state.data,
    dirty: true,
    baseRev: remote['rev'] as int?,
    writeId: writeId,
  );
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

/// True when nothing the person can see differs: the data, whether it waits to be sent, and the conflict.
bool sameVisible(SyncRowState? a, SyncRowState? b) {
  if (a == null || b == null) return a == null && b == null;
  return a.dirty == b.dirty && sameJson(a.data, b.data) && sameJson(a.conflict, b.conflict);
}

/// A row waiting for the person's choice: this device's version and the server's.
class SyncConflict {
  const SyncConflict({required this.table, required this.id, required this.mine, required this.theirs});
  final String table;
  final String id;
  final Map<String, dynamic> mine;
  final Map<String, dynamic> theirs;
}

/// [resolve] for a choice made on the two versions that were on the screen. Null (nothing to do) when there is no
/// conflict any more, or when either version changed since it was shown: the person must see it before it is dropped.
SyncRowState? resolveShown(SyncRowState? state, SyncConflict shown, String choice, String writeId) {
  if (state == null || state.conflict == null) return null;
  if (!sameJson(state.data, shown.mine) || !sameJson(state.conflict, shown.theirs)) return null;
  return resolve(state, choice, writeId);
}
