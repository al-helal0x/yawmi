// OWNER: Member 5 (round L). habit_logic against contracts/test_vectors/habits.json (every case).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/habits/habit_logic.dart';
import 'package:yawmi/shared/models/models.dart';

const String _stamp = '2026-12-01T00:00:00Z';

Map<String, dynamic> _vector() {
  for (final p in ['../contracts/test_vectors/habits.json', 'contracts/test_vectors/habits.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('habits.json not found (run flutter test from mobile/)');
}

// Vector rows carry only the fields the math reads, plus a `deleted` flag.
Map<String, dynamic> _row(Map<String, dynamic> r) => {
      'created_at': _stamp,
      'updated_at': _stamp,
      'title': 'x',
      ...r,
      'deleted_at': r['deleted'] == true ? _stamp : null,
    };

Map<String, dynamic> _tally(int done, int expected, int? pct) => {'done': done, 'expected': expected, 'pct': pct};

void main() {
  final doc = _vector();
  final habits = [for (final h in doc['habits'] as List) Habit.fromJson(_row(h as Map<String, dynamic>))];
  final logs = [for (final l in doc['logs'] as List) HabitLog.fromJson(_row(l as Map<String, dynamic>))];
  Habit habit(Object? id) => habits.firstWhere((h) => h.id == id);

  Object? run(String fn, Map<String, dynamic> a) {
    final ws = a['week_start'] as int;
    switch (fn) {
      case 'day_progress':
        final r = habitDayProgress(habits, logs, a['date'] as String, ws);
        return {
          'items': [
            for (final i in r.items) {'id': i.id, 'done': i.done},
          ],
          'done': r.done,
          'total': r.total,
          'pct': r.pct,
        };
      case 'habit_period':
        final r = habitPeriod(
            habit(a['habit_id']), logs, a['from'] as String, a['to'] as String, a['today'] as String, ws);
        return _tally(r.done, r.expected, r.pct);
      case 'period':
        final r = habitsPeriod(habits, logs, a['from'] as String, a['to'] as String, a['today'] as String, ws);
        return {
          ..._tally(r.done, r.expected, r.pct),
          'top': [
            for (final t in r.top) {'id': t.id, 'pct': t.pct},
          ],
        };
      case 'weekday_pattern':
        return weekdayPattern(
            habit(a['habit_id']), logs, a['from'] as String, a['to'] as String, a['today'] as String, ws);
      default:
        throw StateError('unknown fn $fn');
    }
  }

  group('habits.json', () {
    final cases = doc['cases'] as List;
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i] as Map<String, dynamic>;
      final args = c['args'] as Map<String, dynamic>;
      test('#$i ${c['fn']} $args', () {
        expect(run(c['fn'] as String, args), equals(c['expect']));
      });
    }
  });

  test('two rows with the same updated_at: the larger id wins', () {
    HabitLog row(String id, int value) => HabitLog.fromJson(
        _row({'id': id, 'habit_id': 'quran', 'date': '2026-12-01', 'value': value}));
    final rows = [row('b', 0), row('a', 1)];
    for (final order in [rows, rows.reversed.toList()]) {
      final r = habitDayProgress([habit('quran')], order, '2026-12-01', 7);
      expect(r.done, 0);
    }
  });
}
