// OWNER: Member 4. Riverpod wrapper of [TimerEngine]: the session lives in `shared_preferences` (key yawmi.timer.v1)
// and its length is always computed from the stored start time and the device clock.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import '../../../shared/repo.dart';
import 'timer_engine.dart';
import 'timer_logic.dart';

class SharedPrefsTimerStore implements TimerStore {
  @override
  Future<String?> read() async => (await SharedPreferences.getInstance()).getString(kTimerPrefsKey);

  @override
  Future<void> write(String value) async {
    await (await SharedPreferences.getInstance()).setString(kTimerPrefsKey, value);
  }

  @override
  Future<void> clear() async {
    await (await SharedPreferences.getInstance()).remove(kTimerPrefsKey);
  }
}

class TimerState {
  const TimerState({this.loaded = false, this.session});
  final bool loaded;
  final TimerSession? session;
}

class TimerController extends Notifier<TimerState> {
  late TimerEngine _engine;
  bool _disposed = false;

  @override
  TimerState build() {
    _engine = TimerEngine(store: SharedPrefsTimerStore(), saveActivity: (a) async => repoOf<Activity>().upsert(a));
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    Future<void>.microtask(_load);
    return const TimerState();
  }

  Future<void> _load() async {
    TimerSession? s;
    try {
      s = await _engine.load();
    } catch (_) {
      s = null;
    }
    if (!_disposed) state = TimerState(loaded: true, session: s);
  }

  Future<void> start({required TimerMode mode, required String title, int? plannedMin, String? goalId, GoalDomain domain = GoalDomain.other}) async {
    final s = await _engine.start(mode: mode, title: title, plannedMin: plannedMin, goalId: goalId, domain: domain);
    if (!_disposed) state = TimerState(loaded: true, session: s);
  }

  /// Minutes recorded (0 = nothing). Throws when the activity could not be saved; the session is kept then.
  Future<int> stop({DateTime? at}) async {
    try {
      final minutes = await _engine.stop(at: at);
      if (!_disposed) state = const TimerState(loaded: true);
      return minutes;
    } catch (_) {
      if (!_disposed) state = TimerState(loaded: true, session: _engine.session);
      rethrow;
    }
  }

  Future<void> cancel() async {
    await _engine.cancel();
    if (!_disposed) state = const TimerState(loaded: true);
  }
}

final timerControllerProvider = NotifierProvider<TimerController, TimerState>(TimerController.new);
