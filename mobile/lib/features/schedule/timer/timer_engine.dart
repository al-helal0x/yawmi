// OWNER: Member 4. The timer session: kept on the device (never synced), written as ONE activity when stopped.
// Pure Dart (storage and the activity repository are passed in), so it is unit-tested without Flutter.
import 'dart:convert';

import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import 'timer_logic.dart';

/// `shared_preferences` key of the stored session.
const String kTimerPrefsKey = 'yawmi.timer.v1';

class TimerSession {
  const TimerSession({
    required this.mode,
    required this.startedAt,
    required this.title,
    this.plannedMin,
    this.goalId,
    this.domain = GoalDomain.other,
  });

  final TimerMode mode;
  final DateTime startedAt;
  final String title;
  final int? plannedMin;
  final String? goalId;
  final GoalDomain domain;

  int elapsedS(DateTime now) => elapsedSeconds(startedAt, now);

  String encode() => jsonEncode({
        'v': 1,
        'mode': mode.wire,
        'started_at': startedAt.toUtc().toIso8601String(),
        'title': title,
        if (plannedMin != null) 'planned_min': plannedMin,
        if (goalId != null) 'goal_id': goalId,
        'domain': domain.wire,
      });

  /// A stored session, or null for anything missing or damaged (never throws).
  static TimerSession? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return null;
      final mode = TimerMode.fromWire(j['mode'] as String?);
      final started = DateTime.tryParse('${j['started_at']}');
      final title = j['title'];
      if (mode == null || started == null || title is! String) return null;
      final planned = j['planned_min'];
      if (mode.hasPlan && planned is! int) return null;
      var domain = GoalDomain.other;
      for (final d in GoalDomain.values) {
        if (d.wire == j['domain']) domain = d;
      }
      final goal = j['goal_id'];
      return TimerSession(
        mode: mode,
        startedAt: started.toLocal(),
        title: title,
        plannedMin: planned is int ? planned : null,
        goalId: goal is String ? goal : null,
        domain: domain,
      );
    } catch (_) {
      return null;
    }
  }
}

abstract class TimerStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class TimerEngine {
  TimerEngine({required this.store, required this.saveActivity, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final TimerStore store;
  final Future<void> Function(Activity activity) saveActivity;
  final DateTime Function() _clock;

  TimerSession? session;

  /// Reads the stored session (a damaged one is dropped).
  Future<TimerSession?> load() async {
    final raw = await store.read();
    final s = TimerSession.decode(raw);
    if (s == null && raw != null) await store.clear();
    session = s;
    return s;
  }

  /// Starts a session; when one is already running it is returned unchanged.
  Future<TimerSession> start({required TimerMode mode, required String title, int? plannedMin, String? goalId, GoalDomain domain = GoalDomain.other}) async {
    final running = session;
    if (running != null) return running;
    final s = TimerSession(mode: mode, startedAt: _clock(), title: title, plannedMin: mode.hasPlan ? plannedMin : null, goalId: goalId, domain: domain);
    await store.write(s.encode());
    session = s;
    return s;
  }

  /// Stops the session and writes ONE activity (`done`, the session's start, the minutes). Returns the minutes
  /// recorded; 0 records nothing. [at] = the end chosen by the user for an old session (default: now).
  /// If saving fails the session is kept (and the error rethrown) so nothing is lost.
  Future<int> stop({DateTime? at}) async {
    final s = session;
    if (s == null) return 0;
    session = null; // a second tap on "stop" finds nothing to record twice
    try {
      final minutes = sessionMinutes(s.mode, elapsedSeconds(s.startedAt, at ?? _clock()));
      if (minutes > 0) {
        await saveActivity(Activity.create(
          goalId: s.goalId,
          title: s.title,
          domain: s.domain,
          startedAt: s.startedAt,
          durationMin: minutes,
          status: ActivityStatus.done,
        ));
      }
      await store.clear();
      return minutes;
    } catch (_) {
      session = s;
      rethrow;
    }
  }

  /// Drops the session without recording anything.
  Future<void> cancel() async {
    session = null;
    await store.clear();
  }
}
