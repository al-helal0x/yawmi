// OWNER: Member 4. The timer session: storage on the device, ONE activity when stopped, old sessions, empty storage.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/timer/timer_engine.dart';
import 'package:yawmi/features/schedule/timer/timer_logic.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

class MemTimerStore implements TimerStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
  @override
  Future<void> clear() async => value = null;
}

void main() {
  late MemTimerStore store;
  late List<Activity> saved;
  late DateTime now;
  bool failSave = false;

  TimerEngine engine() => TimerEngine(
        store: store,
        saveActivity: (a) async {
          if (failSave) throw StateError('disk');
          saved.add(a);
        },
        clock: () => now,
      );

  setUp(() {
    store = MemTimerStore();
    saved = [];
    failSave = false;
    now = DateTime(2026, 12, 20, 9);
  });

  test('the key of the stored session', () => expect(kTimerPrefsKey, 'yawmi.timer.v1'));

  test('stop writes ONE done activity: start time, minutes, goal, title, domain', () async {
    final e = engine();
    await e.start(mode: TimerMode.free, title: 'قراءة', goalId: 'g1', domain: GoalDomain.reading);
    now = now.add(const Duration(minutes: 40, seconds: 40));
    expect(await e.stop(), 41); // 40:40 -> 41 (half up)
    expect(saved.length, 1);
    final a = saved.single;
    expect([a.status, a.startedAt, a.durationMin, a.goalId, a.title, a.domain],
        [ActivityStatus.done, DateTime(2026, 12, 20, 9), 41, 'g1', 'قراءة', GoalDomain.reading]);
    expect(store.value, isNull);
    expect(e.session, isNull);
  });

  test('a free session without a goal has no goal_id', () async {
    final e = engine();
    await e.start(mode: TimerMode.free, title: 'جلسة');
    now = now.add(const Duration(minutes: 5));
    await e.stop();
    expect(saved.single.goalId, isNull);
  });

  test('under 30 seconds: nothing is recorded, the session just ends', () async {
    final e = engine();
    await e.start(mode: TimerMode.free, title: 'x');
    now = now.add(const Duration(seconds: 29));
    expect(await e.stop(), 0);
    expect(saved, isEmpty);
    expect(store.value, isNull);
  });

  test('exactly 30 seconds records one minute', () async {
    final e = engine();
    await e.start(mode: TimerMode.free, title: 'x');
    now = now.add(const Duration(seconds: 30));
    expect(await e.stop(), 1);
    expect(saved.single.durationMin, 1);
  });

  test('pomodoro records the focus time only', () async {
    final e = engine();
    await e.start(mode: TimerMode.pomodoro, title: 'x');
    now = now.add(const Duration(minutes: 40)); // 25 focus + 5 break + 10 focus
    expect(await e.stop(), 35);
  });

  test('whole gap and minutes keep the planned minutes; free and pomodoro drop them', () async {
    final a = await engine().start(mode: TimerMode.wholeGap, title: 'x', plannedMin: 52);
    expect(a.plannedMin, 52);
    store.value = null;
    final b = await engine().start(mode: TimerMode.pomodoro, title: 'x', plannedMin: 52);
    expect(b.plannedMin, isNull);
  });

  test('the session survives closing the app: the length comes from the stored start and the clock', () async {
    final first = engine();
    await first.start(mode: TimerMode.minutes, title: 'مذاكرة', plannedMin: 30, goalId: 'g1', domain: GoalDomain.study);
    now = now.add(const Duration(minutes: 25));

    final reopened = engine(); // a new process: nothing in memory
    final s = await reopened.load();
    expect(s, isNotNull);
    expect([s!.mode, s.title, s.plannedMin, s.goalId, s.domain], [TimerMode.minutes, 'مذاكرة', 30, 'g1', GoalDomain.study]);
    expect(s.elapsedS(now), 25 * 60);
    expect(await reopened.stop(), 25);
  });

  test('empty storage: no session, nothing written', () async {
    final e = engine();
    expect(await e.load(), isNull);
    expect(await e.stop(), 0);
    expect(saved, isEmpty);
  });

  test('damaged storage is dropped without a crash', () async {
    for (final bad in ['', 'not json', '[]', '{}', '{"mode":"free"}', '{"mode":"nope","started_at":"2026-12-20T09:00:00Z","title":"x"}', '{"mode":"minutes","started_at":"2026-12-20T09:00:00Z","title":"x"}']) {
      store.value = bad;
      final e = engine();
      expect(await e.load(), isNull, reason: bad);
      expect(store.value, isNull, reason: bad);
    }
  });

  test('starting while one runs keeps the running one', () async {
    final e = engine();
    final first = await e.start(mode: TimerMode.free, title: 'أولى');
    now = now.add(const Duration(minutes: 3));
    final second = await e.start(mode: TimerMode.pomodoro, title: 'ثانية');
    expect(second.title, 'أولى');
    expect(second.startedAt, first.startedAt);
  });

  test('stop twice (double tap) records once', () async {
    final e = engine();
    await e.start(mode: TimerMode.free, title: 'x');
    now = now.add(const Duration(minutes: 10));
    final both = await Future.wait([e.stop(), e.stop()]);
    expect(both..sort(), [0, 10]);
    expect(saved.length, 1);
  });

  test('if saving fails the session is kept and the error is raised', () async {
    final e = engine();
    await e.start(mode: TimerMode.free, title: 'x');
    now = now.add(const Duration(minutes: 10));
    failSave = true;
    await expectLater(e.stop(), throwsA(isA<StateError>()));
    expect(e.session, isNotNull);
    expect(store.value, isNotNull);
    failSave = false;
    expect(await e.stop(), 10);
    expect(saved.length, 1);
  });

  test('cancel records nothing', () async {
    final e = engine();
    await e.start(mode: TimerMode.free, title: 'x');
    now = now.add(const Duration(hours: 1));
    await e.cancel();
    expect(saved, isEmpty);
    expect(store.value, isNull);
    expect(e.session, isNull);
  });

  test('a session older than 12 hours is not recorded by itself; the chosen end is used', () async {
    final e = engine();
    await e.start(mode: TimerMode.free, title: 'x');
    now = now.add(const Duration(hours: 30));
    final s = (await engine().load())!;
    expect(isStaleSession(s.startedAt, now), true);
    expect(saved, isEmpty); // loading never records anything

    final end = resolveEndTime(s.startedAt, now, 10, 30)!; // the user says it ended at 10:30 the same morning
    expect(end, DateTime(2026, 12, 20, 10, 30));
    expect(await e.stop(at: end), 90);
    expect(saved.single.durationMin, 90);
    expect(saved.single.startedAt, DateTime(2026, 12, 20, 9));
  });

  test('the stored start survives a time-zone round trip', () async {
    final e = engine();
    final s = await e.start(mode: TimerMode.free, title: 'x');
    final back = TimerSession.decode(s.encode())!;
    expect(back.startedAt.isAtSameMomentAs(s.startedAt), true);
  });
}
