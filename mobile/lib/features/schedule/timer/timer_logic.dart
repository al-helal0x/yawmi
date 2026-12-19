// OWNER: Member 4. Pure timer rules (contracts/phase4_timer_habit.md §1, vector timer_session.json). No Flutter imports.
// Integer arithmetic only: minutes = floor((2*S + 60) / 120) (half up).

enum TimerMode {
  free('free'),
  wholeGap('whole_gap'),
  minutes('minutes'),
  pomodoro('pomodoro');

  const TimerMode(this.wire);
  final String wire;

  static TimerMode? fromWire(String? s) {
    for (final m in values) {
      if (m.wire == s) return m;
    }
    return null;
  }

  /// whole_gap and minutes have a planned length (a soft cue only).
  bool get hasPlan => this == TimerMode.wholeGap || this == TimerMode.minutes;
}

const int kPomodoroFocusS = 1500;
const int kPomodoroBreakS = 300;
const int kPomodoroCycleS = kPomodoroFocusS + kPomodoroBreakS;

/// A session older than this when the app opens is shown to the user instead of being recorded by itself.
const int kStaleSessionHours = 12;

/// Planned minutes typed by the user.
const int kMinPlannedMin = 1;
const int kMaxPlannedMin = 720;

/// Focus seconds inside [elapsedS] seconds of a pomodoro session.
int pomodoroFocusSeconds(int elapsedS) {
  if (elapsedS <= 0) return 0;
  final rest = elapsedS % kPomodoroCycleS;
  return (elapsedS ~/ kPomodoroCycleS) * kPomodoroFocusS + (rest < kPomodoroFocusS ? rest : kPomodoroFocusS);
}

class PomodoroPhase {
  const PomodoroPhase({required this.phase, required this.cycle, required this.remainingS});

  /// `focus` or `break`.
  final String phase;
  final int cycle; // starts at 1
  final int remainingS;

  bool get isFocus => phase == 'focus';
}

PomodoroPhase pomodoroPhase(int elapsedS) {
  final e = elapsedS < 0 ? 0 : elapsedS;
  final k = e ~/ kPomodoroCycleS;
  final rem = e % kPomodoroCycleS;
  if (rem < kPomodoroFocusS) return PomodoroPhase(phase: 'focus', cycle: k + 1, remainingS: kPomodoroFocusS - rem);
  return PomodoroPhase(phase: 'break', cycle: k + 1, remainingS: kPomodoroCycleS - rem);
}

/// Minutes to record for a stopped session; 0 = record nothing. Pomodoro counts its focus seconds only.
int sessionMinutes(TimerMode mode, int elapsedS) {
  final s = elapsedS < 0 ? 0 : elapsedS;
  final focus = mode == TimerMode.pomodoro ? pomodoroFocusSeconds(s) : s;
  return (2 * focus + 60) ~/ 120;
}

class PlanState {
  const PlanState({required this.reached, required this.remainingS});
  final bool reached;
  final int remainingS;
}

PlanState planState(int plannedMin, int elapsedS) {
  final planned = plannedMin * 60;
  final left = planned - elapsedS;
  return PlanState(reached: elapsedS >= planned, remainingS: left < 0 ? 0 : left);
}

/// Whole seconds from [startedAt] to [now]; never negative (the clock may have been moved back).
int elapsedSeconds(DateTime startedAt, DateTime now) {
  final s = now.difference(startedAt).inSeconds;
  return s < 0 ? 0 : s;
}

bool isStaleSession(DateTime startedAt, DateTime now) => now.difference(startedAt) > const Duration(hours: kStaleSessionHours);

/// The end time the user means by a clock time: the first moment with that HH:MM after [startedAt].
/// Null when it lies in the future (after [now]).
DateTime? resolveEndTime(DateTime startedAt, DateTime now, int hour, int minute) {
  var end = DateTime(startedAt.year, startedAt.month, startedAt.day, hour, minute);
  while (!end.isAfter(startedAt)) {
    end = DateTime(end.year, end.month, end.day + 1, hour, minute);
  }
  return end.isAfter(now) ? null : end;
}

/// Planned minutes typed by the user (Arabic-Indic digits accepted), or null when not a whole number in range.
int? parsePlannedMinutes(String text) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final r in text.trim().runes) {
    final c = String.fromCharCode(r);
    final i = arabic.indexOf(c);
    b.write(i >= 0 ? '$i' : c);
  }
  final t = b.toString();
  if (!RegExp(r'^[0-9]{1,4}$').hasMatch(t)) return null;
  final v = int.parse(t);
  return v < kMinPlannedMin || v > kMaxPlannedMin ? null : v;
}

/// `H:MM:SS` under an hour is `MM:SS`.
String formatClock(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
}
