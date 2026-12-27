// OWNER: Member 5 (round M). step_logic and insights_logic against contracts/test_vectors/round_m.json (every case).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/habits/insights_logic.dart';
import 'package:yawmi/features/habits/step_logic.dart';
import 'package:yawmi/shared/models/models.dart';

const String _stamp = '2026-12-01T00:00:00Z';

Map<String, dynamic> _vector() {
  for (final p in ['../contracts/test_vectors/round_m.json', 'contracts/test_vectors/round_m.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('round_m.json not found (run flutter test from mobile/)');
}

// Vector rows carry only the fields the math reads, plus a `deleted` flag.
Map<String, dynamic> _row(dynamic r) {
  final row = r as Map<String, dynamic>;
  return {
    'created_at': _stamp,
    'updated_at': _stamp,
    'title': 'x',
    ...row,
    'deleted_at': row['deleted'] == true ? _stamp : null,
  };
}

Map<String, dynamic> _day(RoutineDay d) => {
      'due': d.due,
      'steps': [
        for (final s in d.steps) {'id': s.id, 'at': s.at, 'state': s.state},
      ],
      'current': d.current,
      'left_min': d.leftMin,
      'done': d.done,
      'total': d.total,
      'end': d.end,
    };

Map<String, dynamic> _reviewRow(ReviewRow r) => {'id': r.id, 'done': r.done, 'expected': r.expected, 'pct': r.pct};

Map<String, dynamic> _group(StatGroup g) => {'key': g.key, 'minutes': g.minutes};

void main() {
  final v = _vector();
  final lists = [for (final r in v['step_lists'] as List) StepList.fromJson(_row(r))];
  final stepLogs = [for (final r in v['step_logs'] as List) StepLog.fromJson(_row(r))];
  final habits = [for (final r in v['habits'] as List) Habit.fromJson(_row(r))];
  final habitLogs = [for (final r in v['habit_logs'] as List) HabitLog.fromJson(_row(r))];
  final activities = [
    for (final r in v['activities'] as List)
      StatActivity(
        localDate: r['local_date'] as String,
        durationMin: r['duration_min'] as int,
        domain: r['domain'] as String,
        goalId: r['goal_id'] as String?,
        status: r['status'] as String,
        deleted: r['deleted'] as bool,
      ),
  ];
  final cases = v['cases'] as List;

  Object? run(String fn, Map<String, dynamic> a) {
    StepList list() => lists.firstWhere((l) => l.id == a['list_id']);
    switch (fn) {
      case 'routine_day':
        return _day(routineDay(list(), stepLogs, a['date'] as String, a['now'] as String?));
      case 'routine_week':
        return [
          for (final d in routineWeek(list(), stepLogs, a['today'] as String, a['week_start'] as int))
            {'date': d.date, 'done': d.done, 'total': d.total},
        ];
      case 'year':
        final y = habitsYear(habits, habitLogs, a['year'] as int, a['today'] as String, a['week_start'] as int);
        return {'months': y.months, 'best': y.best, 'span': y.span};
      case 'review':
        final r = weekReview(habits, habitLogs, a['today'] as String, a['week_start'] as int);
        final weak = r.weak;
        return {
          'from': r.from,
          'to': r.to,
          'done': r.done,
          'expected': r.expected,
          'pct': r.pct,
          'good': [for (final g in r.good) _reviewRow(g)],
          'weak': weak == null ? null : {..._reviewRow(weak), 'lower_to': weak.lowerTo},
        };
      case 'week_stats':
        final s = weekStats(activities, a['date'] as String, a['week_start'] as int);
        final top = s.topDay;
        return {
          'from': s.from,
          'total': s.total,
          'previous': s.previous,
          'days': s.days,
          'groups': [for (final g in s.groups) _group(g)],
          'top_day': top == null ? null : {'date': top.date, 'minutes': top.minutes, 'group': _group(top.group)},
        };
    }
    throw StateError('unknown vector fn: $fn');
  }

  test('round_m.json has cases', () => expect(cases, isNotEmpty));

  for (var i = 0; i < cases.length; i++) {
    final c = cases[i] as Map<String, dynamic>;
    final fn = c['fn'] as String;
    final args = c['args'] as Map<String, dynamic>;
    test('case $i: $fn $args', () => expect(run(fn, args), c['expect']));
  }

  test('rows with the same updated_at: the larger id wins, a deleted row is ignored', () {
    StepLog log(String id, String state, {bool deleted = false}) => StepLog.fromJson(_row(<String, dynamic>{
          'id': id,
          'list_id': 'm',
          'step_id': 'fajr',
          'date': '2026-12-22',
          'state': state,
          'deleted': deleted,
        }));
    final list = lists.firstWhere((l) => l.id == 'm');
    final rows = [log('b', 'skipped'), log('a', 'done'), log('c', 'done', deleted: true)];
    final day = routineDay(list, rows, '2026-12-22', null);
    expect(day.steps.first.state, 'skipped');
    expect(day.done, 0);
    expect(day.current, 'sport');
  });
}
