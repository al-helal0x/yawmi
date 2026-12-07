// OWNER: Member 4. Rule P (duration prefill), trip-leg helpers and the "today's tasks" panel logic.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/tasks_panel_logic.dart';
import 'package:yawmi/features/schedule/trip_legs_logic.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

const _s = '2026-01-01T00:00:00Z';

Routine _commute(String id, {String? from, String? to, int? dur, String? anchor, String? side, bool deleted = false}) => Routine.fromJson({
      'id': id, 'created_at': _s, 'updated_at': _s, 'title': id, 'kind': 'commute', 'day_of_week': 1, 'duration_min': dur,
      'from_place_id': from, 'to_place_id': to, 'anchor_routine_id': anchor, 'anchor_side': side, if (deleted) 'deleted_at': _s,
    });

Trip _trip(String from, String to, int min, int day, {bool deleted = false}) => Trip.fromJson({
      'id': 't$day$from$to', 'created_at': _s, 'updated_at': _s, 'from_place_id': from, 'to_place_id': to,
      'started_at': DateTime.utc(2026, 11, day, 7).toIso8601String(), 'duration_min': min, 'source': 'auto', if (deleted) 'deleted_at': _s,
    });

Idea _idea(String id, {String kind = 'task', String status = 'active', int priority = 0, String? due, String created = '2026-11-01T00:00:00Z', String? updated}) => Idea.fromJson({
      'id': id, 'created_at': created, 'updated_at': updated ?? created, 'title': id, 'kind': kind, 'status': status, 'priority': priority, 'remind_date': due,
    });

void main() {
  group('rule P — prefill', () {
    test('no routine and no trips: no prefill', () => expect(prefillDuration(tripDurationsOldestFirst: const []), isNull));
    test('routine only: its duration', () => expect(prefillDuration(routineMin: 40, tripDurationsOldestFirst: const []), 40));
    test('trips only: floor((2S+n)/(2n)) — round half up', () {
      expect(prefillDuration(tripDurationsOldestFirst: [30, 31]), 31); // 30.5 -> 31
      expect(prefillDuration(tripDurationsOldestFirst: [30, 30, 31]), 30); // 30.33 -> 30
      expect(prefillDuration(tripDurationsOldestFirst: [10, 11, 11, 11]), 11); // 10.75 -> 11
    });
    test('the routine counts as the first observation while the window has room', () {
      expect(prefillDuration(routineMin: 40, tripDurationsOldestFirst: [50]), 45);
      expect(prefillDuration(routineMin: 40, tripDurationsOldestFirst: [50, 50]), 47); // 140/3 = 46.67
    });
    test('with 8 trips the routine is out; only the last 8 count', () {
      expect(prefillDuration(routineMin: 100, tripDurationsOldestFirst: List.filled(8, 30)), 30);
      expect(prefillDuration(routineMin: 100, tripDurationsOldestFirst: [999, ...List.filled(8, 30)]), 30); // oldest dropped
      expect(prefillDuration(routineMin: 100, tripDurationsOldestFirst: List.filled(7, 30)), 39); // (100+210)/8 = 38.75 -> 39
    });
    test('prefillForPair uses the matching commute routine and only the same pair\'s local trips', () {
      final routines = [_commute('a', from: 'H', to: 'U', dur: 40), _commute('legB', from: 'H', to: 'U', dur: 90, anchor: 'x', side: 'before')];
      final trips = [_trip('H', 'U', 50, 1), _trip('U', 'H', 99, 2), _trip('H', 'U', 60, 3, deleted: true)];
      expect(prefillForPair(routines: routines, trips: trips, fromId: 'H', toId: 'U'), 45); // (40 + 50)/2
      expect(prefillForPair(routines: routines, trips: trips, fromId: 'U', toId: 'H'), 99);
      expect(prefillForPair(routines: routines, trips: trips, fromId: 'H', toId: null), isNull);
      expect(prefillForPair(routines: const [], trips: const [], fromId: 'H', toId: 'U'), isNull);
      // editing a routine: its own duration is not "the matching routine"
      expect(prefillForPair(routines: routines, trips: const [], fromId: 'H', toId: 'U', exceptRoutineId: 'a'), 90);
    });
  });

  group('legs', () {
    test('legOf / legsOf: one live leg per side, deleted ones ignored, before first', () {
      final rs = [
        _commute('after', anchor: 'm', side: 'after'),
        _commute('before', anchor: 'm', side: 'before'),
        _commute('gone', anchor: 'm', side: 'before', deleted: true),
        _commute('other', anchor: 'z', side: 'after'),
      ];
      expect(legOf(rs, 'm', kLegBefore)!.id, 'before');
      expect(legOf(rs, 'm', kLegAfter)!.id, 'after');
      expect(legsOf(rs, 'm').map((r) => r.id).toList(), ['before', 'after']);
      expect(legOf(rs, 'nothing', kLegAfter), isNull);
      expect(isLeg(rs.first), true);
    });

    test('overrides: only active/duration_min, round-trip, pruned with the days', () {
      final o = legOverrides(offDays: {7}, durationByDay: {1: 150, 7: 99});
      expect(o, {'1': {'duration_min': 150}, '7': {'duration_min': 99, 'active': false}});
      final back = readLegOverrides(o);
      expect(back.off, {7});
      expect(back.duration, {1: 150, 7: 99});
      expect(pruneOverrides(o, {1}), {'1': {'duration_min': 150}});
      expect(readLegOverrides({'3': {'end_time': '10:00'}, 'x': 1}).off, isEmpty);
      expect(legKeysAreSubsetOfOverrideKeys(), true);
      expect(legTitle('البيت', 'الجامعة'), 'رحلة: البيت ← الجامعة');
    });
  });

  group('today\'s tasks panel (§8)', () {
    final today = DateTime(2026, 11, 16);

    test('open = inbox or active tasks; done/archived/other kinds/deleted are not', () {
      final l = orderOpenTasks([_idea('a'), _idea('b', kind: 'book'), _idea('c', status: 'done'), _idea('d', status: 'inbox'), _idea('e', status: 'archived')], today);
      expect(l.map((e) => e.id).toSet(), {'a', 'd'});
    });

    test('groups urgent / due / rest, newest created first inside a group, ties keep input order', () {
      final l = orderOpenTasks([
        _idea('rest-old', created: '2026-11-01T00:00:00Z'),
        _idea('due-today', due: '2026-11-16', created: '2026-11-02T00:00:00Z'),
        _idea('urgent-old', priority: 3, created: '2026-11-03T00:00:00Z'),
        _idea('overdue-new', due: '2026-11-10', created: '2026-11-09T00:00:00Z'),
        _idea('rest-new', created: '2026-11-08T00:00:00Z'),
        _idea('urgent-new', priority: 3, created: '2026-11-07T00:00:00Z'),
        _idea('tie-1', created: '2026-11-04T00:00:00Z'),
        _idea('tie-2', created: '2026-11-04T00:00:00Z'),
      ], today);
      expect(l.map((e) => e.id).toList(), ['urgent-new', 'urgent-old', 'overdue-new', 'due-today', 'rest-new', 'tie-1', 'tie-2', 'rest-old']);
    });

    test('quick add: kind=task, status=active, blank title ignored', () {
      final t = quickTask('  اشتر حليباً  ')!;
      expect(t.title, 'اشتر حليباً');
      expect(t.kind, IdeaKind.task);
      expect(t.status, IdeaStatus.active);
      expect(t.priority, 0);
      expect(quickTask('   '), isNull);
    });

    test('tick toggles done/active; ticked tasks of today stay listed so they can be un-ticked', () {
      expect(toggledStatusPatch(_idea('a')), {'status': 'done'});
      expect(toggledStatusPatch(_idea('a', status: 'done')), {'status': 'active'});
      final d = doneToday([_idea('x', status: 'done', updated: '2026-11-16T10:00:00'), _idea('y', status: 'done', updated: '2026-11-01T10:00:00'), _idea('z')], today);
      expect(d.map((e) => e.id).toList(), ['x']);
    });
  });
}
