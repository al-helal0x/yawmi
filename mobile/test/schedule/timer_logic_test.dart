// OWNER: Member 4. Timer rules against contracts/test_vectors/timer_session.json: EVERY case of the vector.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/timer/timer_logic.dart';

Map<String, dynamic> _vector() => jsonDecode(File('../contracts/test_vectors/timer_session.json').readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> _list(Object? o) => [for (final x in o as List) Map<String, dynamic>.from(x as Map)];

void main() {
  final v = _vector();

  group('session_minutes', () {
    final cases = _list(v['session_minutes']);
    test('the vector is not empty', () => expect(cases.length, greaterThan(20)));
    for (final c in cases) {
      test('${c['mode']} ${c['elapsed_s']}s -> ${c['minutes']}', () {
        final mode = TimerMode.fromWire(c['mode'] as String);
        expect(mode, isNotNull);
        expect(sessionMinutes(mode!, c['elapsed_s'] as int), c['minutes']);
      });
    }
  });

  group('pomodoro_phase', () {
    for (final c in _list(v['pomodoro_phase'])) {
      test('${c['elapsed_s']}s', () {
        final p = pomodoroPhase(c['elapsed_s'] as int);
        expect(p.phase, c['phase']);
        expect(p.cycle, c['cycle']);
        expect(p.remainingS, c['remaining_s']);
      });
    }
  });

  group('plan_state', () {
    for (final c in _list(v['plan_state'])) {
      test('${c['planned_min']} min, ${c['elapsed_s']}s', () {
        final s = planState(c['planned_min'] as int, c['elapsed_s'] as int);
        expect(s.reached, c['reached']);
        expect(s.remainingS, c['remaining_s']);
      });
    }
  });

  group('edges', () {
    test('under 30 seconds records nothing, in every mode', () {
      for (final m in TimerMode.values) {
        expect(sessionMinutes(m, 0), 0, reason: m.wire);
        expect(sessionMinutes(m, 29), 0, reason: m.wire);
      }
    });

    test('a clock moved back (negative elapsed) is zero, not a crash', () {
      expect(sessionMinutes(TimerMode.free, -500), 0);
      expect(pomodoroPhase(-5).phase, 'focus');
      expect(elapsedSeconds(DateTime(2026, 12, 20, 10), DateTime(2026, 12, 20, 9)), 0);
    });

    test('pomodoro: a session stopped in the break counts the whole focus of that cycle, nothing more', () {
      expect(sessionMinutes(TimerMode.pomodoro, 1500), 25);
      expect(sessionMinutes(TimerMode.pomodoro, 1799), 25);
      expect(sessionMinutes(TimerMode.pomodoro, 1800 + 29), 25);
      expect(sessionMinutes(TimerMode.pomodoro, 1800 + 30), 26);
    });

    test('whole seconds only: a fraction of a second does not count', () {
      final a = DateTime(2026, 12, 20, 10);
      expect(elapsedSeconds(a, a.add(const Duration(milliseconds: 29999))), 29);
      expect(sessionMinutes(TimerMode.free, elapsedSeconds(a, a.add(const Duration(milliseconds: 29999)))), 0);
    });

    test('the plan state is a soft cue only: it never changes the minutes', () {
      expect(planState(25, 99999).reached, true);
      expect(sessionMinutes(TimerMode.minutes, 99999), 1667);
    });

    test('stale after MORE than 12 hours', () {
      final start = DateTime(2026, 12, 20, 8);
      expect(isStaleSession(start, start.add(const Duration(hours: 12))), false);
      expect(isStaleSession(start, start.add(const Duration(hours: 12, seconds: 1))), true);
    });

    test('the end time the user picks: first such time after the start, never in the future', () {
      final start = DateTime(2026, 12, 20, 22, 30);
      final now = DateTime(2026, 12, 21, 12);
      expect(resolveEndTime(start, now, 23, 15), DateTime(2026, 12, 20, 23, 15));
      expect(resolveEndTime(start, now, 1, 0), DateTime(2026, 12, 21, 1, 0)); // after midnight
      expect(resolveEndTime(start, now, 22, 30), isNull); // the same HH:MM as the start means the next day, which is after now
      expect(resolveEndTime(start, now, 13, 0), isNull); // later than now
    });

    test('planned minutes typed by the user', () {
      expect(parsePlannedMinutes('25'), 25);
      expect(parsePlannedMinutes(' ٤٥ '), 45);
      expect(parsePlannedMinutes('720'), 720);
      for (final bad in ['', '0', '721', '-5', '1.5', 'abc', '0x10', '12345']) {
        expect(parsePlannedMinutes(bad), isNull, reason: bad);
      }
    });

    test('clock text', () {
      expect(formatClock(0), '00:00');
      expect(formatClock(75), '01:15');
      expect(formatClock(3600), '1:00:00');
      expect(formatClock(3725), '1:02:05');
    });
  });
}
