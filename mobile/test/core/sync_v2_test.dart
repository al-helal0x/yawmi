// OWNER: Member 4. Every case of contracts/test_vectors/sync_v2.json against core/sync/sync_v2.dart, with a fake server
// that applies contracts/sync_v2.md §1 (as supabase/migrations/0017_sync_rev.sql does).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/sync/sync_v2.dart';

List<dynamic> _vectors() {
  for (final p in ['../contracts/test_vectors/sync_v2.json', 'contracts/test_vectors/sync_v2.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as List<dynamic>;
  }
  throw StateError('sync_v2.json not found');
}

Map<String, dynamic>? _map(Object? v) => v == null ? null : Map<String, dynamic>.from(v as Map);

/// One row on the server.
class FakeRow {
  FakeRow(Map<String, dynamic>? initial) : row = initial == null ? null : Map.of(initial);

  Map<String, dynamic>? row;

  /// The stored row, or null for `sync_conflict`.
  Map<String, dynamic>? upsert(Map<String, dynamic> p) {
    final base = p['base_rev'] as int?;
    final writeId = p['write_id'] as String?;
    final old = row;
    if (old == null) {
      row = {...content(p), 'rev': 1, 'write_id': writeId};
    } else {
      if (base != null) {
        if (writeId != null && writeId == old['write_id']) return Map.of(old);
        if (base != old['rev']) return null;
      }
      row = {...content(p), 'rev': (old['rev'] as int) + 1, 'write_id': writeId ?? old['write_id']};
    }
    return Map.of(row!);
  }
}

class _Flight {
  _Flight(this.writeId, this.row);
  final String? writeId;
  final Map<String, dynamic> row;
}

void _runCase(Map<String, dynamic> c) {
  final initial = _map(c['initial']);
  final server = FakeRow(initial);
  final devices = <String, SyncRowState?>{
    for (final n in ['A', 'B']) n: initial == null ? null : onPull(null, initial),
  };
  final flight = <String, _Flight>{};

  final steps = c['steps'] as List<dynamic>;
  for (var i = 0; i < steps.length; i++) {
    final s = _map(steps[i])!;
    final op = s['op'] as String;
    final d = s['device'] as String;
    final where = '${c['name']} · step $i ($op $d)';
    Map<String, dynamic>? sent;
    var refused = false;

    if (op == 'edit') {
      devices[d] = edit(devices[d], _map(s['data'])!, s['write_id'] as String);
    } else if (op == 'push' || op == 'send') {
      sent = payload(devices[d]);
      if (sent != null) {
        devices[d] = markSent(devices[d]!);
        final got = server.upsert(sent);
        if (got == null) {
          devices[d] = onPull(devices[d], Map.of(server.row!));
          refused = true;
        } else if (op == 'push') {
          devices[d] = afterPush(devices[d]!, sent['write_id'] as String?, got);
        } else if (s['reply'] == 'later') {
          flight[d] = _Flight(sent['write_id'] as String?, got);
        }
      }
      expect(sent, s['sent'], reason: '$where: sent');
    } else if (op == 'reply') {
      final f = flight.remove(d)!;
      devices[d] = afterPush(devices[d]!, f.writeId, f.row);
    } else if (op == 'pull') {
      devices[d] = onPull(devices[d], Map.of(server.row!));
    } else if (op == 'resolve') {
      devices[d] = resolve(devices[d]!, s['choice'] as String, s['write_id'] as String?);
    } else {
      fail('$where: unknown op');
    }

    expect(refused, s['refused'] ?? false, reason: '$where: refused');
    expect(devices[d]!.toJson(), s['state'], reason: '$where: state');
  }
  expect(server.row, c['server'], reason: '${c['name']}: server');
}

void main() {
  final cases = _vectors();

  test('the vectors file is not empty', () => expect(cases, isNotEmpty));

  for (final raw in cases) {
    final c = _map(raw)!;
    test('sync_v2: ${c['name']}', () => _runCase(c));
  }

  // Outside the vectors: a row that was dirty before the upgrade (no base_rev, no write_id).
  group('row edited before the upgrade', () {
    const legacy = SyncRowState(data: {'id': 'r1', 'title': 'mine'}, dirty: true, baseRev: null, writeId: null);

    test('is sent without a version check', () {
      expect(payload(legacy), {'id': 'r1', 'title': 'mine', 'base_rev': null, 'write_id': null});
      expect(markSent(legacy).sent, isEmpty);
    });

    test('a different server row without a write id is a conflict, not a silent overwrite', () {
      final s = onPull(legacy, {'id': 'r1', 'title': 'server', 'rev': 3, 'write_id': null});
      expect(s.data['title'], 'mine');
      expect(s.dirty, isTrue);
      expect(s.conflict!['title'], 'server');
    });
  });

  test('server timestamps do not make equal content differ', () {
    const s = SyncRowState(
      data: {'id': 'r1', 'title': 'same', 'updated_at': '2026-12-27T10:00:00.000Z'},
      dirty: true,
      baseRev: 1,
      writeId: 'a1',
    );
    final next = onPull(s, {'id': 'r1', 'title': 'same', 'updated_at': '2026-12-27T11:00:00.000Z', 'rev': 2, 'write_id': 'b1'});
    expect(next.dirty, isFalse);
    expect(next.conflict, isNull);
  });
}
