// OWNER: Member 4. Sync reliability without a network: the watchdog, error classes, the auth policy, the Realtime
// re-subscribe loop (with a fake timer) and the event log (nothing but time, kind, table, code, duration).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/sync/sync_core.dart';
import 'package:yawmi/core/sync/sync_reliability.dart';

class FakeTimer implements Timer {
  FakeTimer(this.delay, this.callback);
  final Duration delay;
  final void Function() callback;
  bool cancelled = false;
  bool fired = false;
  @override
  void cancel() => cancelled = true;
  @override
  bool get isActive => !cancelled && !fired;
  @override
  int get tick => 0;
  void fire() {
    if (cancelled || fired) return;
    fired = true;
    callback();
  }
}

class Harness {
  final List<FakeTimer> timers = [];
  final List<void Function(String, Object?)> channels = [];
  final List<int> unsubscribed = [];
  final List<SyncEvent> events = [];
  int pulls = 0;
  bool subscribeThrows = false;

  late final RealtimeSupervisor sup = RealtimeSupervisor(
    subscribe: (onStatus) {
      if (subscribeThrows) throw StateError('no socket');
      channels.add(onStatus);
      return channels.length - 1;
    },
    unsubscribe: (h) => unsubscribed.add(h as int),
    fullPull: () => pulls++,
    log: events.add,
    schedule: (d, f) {
      final t = FakeTimer(d, f);
      timers.add(t);
      return t;
    },
    clock: () => DateTime.utc(2026, 12, 20, 9),
  );

  void status(int channel, String s) => channels[channel](s, null);
  List<int> get delays => [for (final t in timers) t.delay.inSeconds];
}

void main() {
  group('watchdog', () {
    test('a run that lasts too long is left behind with a watchdog error', () async {
      final never = Completer<int>();
      await expectLater(withWatchdog(() => never.future, limit: const Duration(milliseconds: 30)), throwsA(isA<SyncWatchdogException>()));
    });

    test('a run inside the limit returns its result; the limit is 3 minutes', () async {
      expect(await withWatchdog(() async => 7, limit: const Duration(seconds: 1)), 7);
      expect(kSyncWatchdog, const Duration(minutes: 3));
    });

    test('an abandoned run does not block the next job (the engine lock chain)', () async {
      var lock = Future<void>.value();
      Future<T> exclusive<T>(Future<T> Function() f) {
        final c = Completer<T>();
        lock = lock.then((_) async {
          try {
            c.complete(await withWatchdog(f, limit: const Duration(milliseconds: 30)));
          } catch (e, st) {
            c.completeError(e, st);
          }
        });
        return c.future;
      }

      final hung = exclusive<int>(() => Completer<int>().future);
      final next = exclusive<int>(() async => 2);
      await expectLater(hung, throwsA(isA<SyncWatchdogException>()));
      expect(await next, 2);
    });
  });

  group('classifying errors', () {
    test('what counts as an auth failure', () {
      expect(isAuthFailure(code: 'PGRST301'), true);
      expect(isAuthFailure(message: 'JWT expired'), true);
      expect(isAuthFailure(status: 401), true);
      expect(isAuthFailure(code: '23505', message: 'duplicate key'), false);
      expect(isAuthFailure(code: '42501', message: 'permission denied'), false);
    });

    test('what counts as an invalid refresh token', () {
      expect(isInvalidRefreshToken(message: 'Invalid Refresh Token: Refresh Token Not Found'), true);
      expect(isInvalidRefreshToken(message: 'Invalid Refresh Token: Already Used'), true);
      expect(isInvalidRefreshToken(code: 'refresh_token_not_found'), true);
      expect(isInvalidRefreshToken(message: 'socket closed'), false);
    });

    test('events of each error: offline is not an error, the codes are short and safe', () {
      final at = DateTime.utc(2026, 12, 20);
      String kind(Object e) => eventsForError(e, at: at).first.kind;
      expect(kind(SyncOfflineException('x')), kEvOffline);
      expect(kind(SyncAuthException('goals')), kEvAuth);
      expect(kind(SyncSignInAgainException()), kEvSignInAgain);
      expect(kind(SyncWatchdogException(const Duration(minutes: 3))), kEvWatchdog);
      expect(kind(TimeoutException('slow')), kEvOffline);
      expect(kind(StateError('boom')), kEvError);
      final remote = eventsForError(SyncRemoteException('goals', '23505 duplicate key value violates unique constraint "goals_pkey" Key (id)=(abc)'), at: at).single;
      expect([remote.kind, remote.table, remote.code], [kEvRemoteError, 'goals', '23505']);
    });

    test('a partial failure gives one line per failing table, at most three', () {
      final e = SyncPartialFailure(['SyncRemoteException(goals): 42501 permission denied', 'SyncRemoteException(ideas): PGRST116 no rows', 'a', 'b', 'c']);
      final ev = eventsForError(e, at: DateTime.utc(2026, 12, 20));
      expect(ev.length, 3);
      expect([ev[0].table, ev[0].code, ev[1].table, ev[1].code], ['goals', '42501', 'ideas', 'PGRST116']);
    });
  });

  group('the auth policy', () {
    test('refresh once, retry once', () async {
      var calls = 0, refreshed = 0;
      final r = await withAuthRetry(() async {
        if (++calls == 1) throw SyncAuthException('goals');
        return 'ok';
      }, () async => refreshed++);
      expect([r, calls, refreshed], ['ok', 2, 1]);
    });

    test('no network while refreshing = offline, not an error', () async {
      await expectLater(
          withAuthRetry<int>(() async => throw SyncAuthException('goals'), () async => throw SyncOfflineException('no net')), throwsA(isA<SyncOfflineException>()));
    });

    test('an invalid refresh token asks to sign in again', () async {
      await expectLater(
          withAuthRetry<int>(() async => throw SyncAuthException('goals'), () async => throw SyncSignInAgainException()), throwsA(isA<SyncSignInAgainException>()));
    });

    test('other errors are not retried', () async {
      var calls = 0;
      await expectLater(withAuthRetry<int>(() async {
        calls++;
        throw SyncRemoteException('goals', 'x');
      }, () async {}), throwsA(isA<SyncRemoteException>()));
      expect(calls, 1);
    });
  });

  group('Realtime supervision', () {
    test('subscribes on start; a first "subscribed" logs nothing and pulls nothing', () {
      final h = Harness()..sup.start();
      expect(h.channels.length, 1);
      h.status(0, 'subscribed');
      expect([h.events, h.pulls, h.sup.isDown], [isEmpty, 0, false]);
    });

    test('a drop re-subscribes after 5, then 15, then 60, 60 seconds', () {
      final h = Harness()..sup.start();
      h.status(0, 'subscribed');
      h.status(0, 'channelError');
      expect(h.delays, [5]);
      h.timers.last.fire();
      expect(h.channels.length, 2);
      h.status(1, 'timedOut');
      h.timers.last.fire();
      h.status(2, 'closed');
      h.timers.last.fire();
      h.status(3, 'channelError');
      h.timers.last.fire();
      expect(h.delays, [5, 15, 60, 60]);
      expect(h.unsubscribed, [0, 1, 2, 3]); // the old channel is dropped before a new one
    });

    test('the three drop statuses all count; "down" is logged once per drop, with its status', () {
      for (final s in ['channelError', 'closed', 'timedOut']) {
        final h = Harness()..sup.start();
        h.status(0, s);
        h.status(0, s);
        expect(h.events.map((e) => [e.kind, e.code]).toList(), [
          [kEvRealtimeDown, s]
        ]);
        expect(h.timers.length, 1, reason: 'one pending retry, not two');
      }
    });

    test('when it is back: "up" is logged, ONE full pull is made and the delays start again', () {
      final h = Harness()..sup.start();
      h.status(0, 'channelError');
      h.timers.last.fire();
      h.status(1, 'subscribed');
      expect(h.events.map((e) => e.kind).toList(), [kEvRealtimeDown, kEvRealtimeUp]);
      expect([h.pulls, h.sup.isDown, h.sup.attempts], [1, false, 0]);
      h.status(1, 'subscribed'); // a repeated status does not pull again
      expect(h.pulls, 1);
      h.status(1, 'closed');
      expect(h.timers.last.delay.inSeconds, 5);
    });

    test('a status of an OLD channel is ignored (our own unsubscribe reports "closed")', () {
      final h = Harness()..sup.start();
      h.status(0, 'channelError');
      h.timers.last.fire(); // channel 1 now
      h.status(0, 'closed'); // late word from channel 0
      expect(h.timers.length, 1);
      expect(h.sup.isDown, true);
      h.status(1, 'subscribed');
      expect(h.sup.isDown, false);
    });

    test('a subscribe that throws is a drop, not a crash', () {
      final h = Harness()..subscribeThrows = true;
      h.sup.start();
      expect(h.events.single.kind, kEvRealtimeDown);
      expect(h.timers.length, 1);
    });

    test('stop cancels the pending retry and ignores everything after', () {
      final h = Harness()..sup.start();
      h.status(0, 'closed');
      final t = h.timers.last;
      h.sup.stop();
      expect(t.cancelled, true);
      h.status(0, 'subscribed');
      expect(h.pulls, 0);
      expect(h.unsubscribed, [0]);
      t.fire();
      expect(h.channels.length, 1);
    });
  });

  group('the event log', () {
    SyncEvent ev(String kind, {String? table, String? code, int minute = 0}) => SyncEvent(at: DateTime.utc(2026, 12, 20, 9, minute), kind: kind, table: table, code: code, durationMs: 120);

    test('keeps the newest 20', () {
      final log = SyncEventLog();
      for (var i = 0; i < 30; i++) {
        log.add(ev(i.isEven ? kEvOk : kEvOffline, minute: i));
      }
      expect(log.events.length, kSyncEventCapacity);
      expect(log.events.last.at.minute, 29);
      expect(log.events.first.at.minute, 10);
    });

    test('the same event in a row is one line with a count', () {
      final log = SyncEventLog();
      for (var i = 0; i < 5; i++) {
        log.add(ev(kEvOffline, minute: i));
      }
      expect(log.events.length, 1);
      expect([log.events.single.count, log.events.single.at.minute], [5, 4]);
      log.add(ev(kEvOk));
      log.add(ev(kEvOffline));
      expect(log.events.length, 3);
    });

    test('only a code-shaped code and a table-shaped table are kept: no message, e-mail, token or row content', () {
      final log = SyncEventLog();
      log.add(ev(kEvRemoteError, table: 'goals', code: 'a@b.com'));
      log.add(ev(kEvRemoteError, table: 'goals; drop', code: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.xxxxxxxxxxxxxxxx'));
      log.add(ev(kEvRemoteError, table: 'goals', code: 'duplicate key value'));
      expect([for (final e in log.events) '${e.table}/${e.code}'], ['goals/null', 'null/null', 'goals/null']);
    });

    test('the diagnostic text: the log, the app version and the platform, and nothing else', () {
      final log = SyncEventLog();
      log.add(ev(kEvRemoteError, table: 'goals', code: '23505'));
      log.add(ev(kEvRealtimeDown, code: 'timedOut'));
      final text = log.diagnostics(appVersion: '0.1.0+1', platform: 'android', now: DateTime.utc(2026, 12, 20, 10));
      expect(text, contains('app: 0.1.0+1'));
      expect(text, contains('platform: android'));
      expect(text, contains('remote_error goals 23505 120ms'));
      expect(text, contains('realtime_down - timedOut 120ms'));
      expect(text.contains('@'), false);
      expect(text.split('\n').length, lessThan(15));
    });
  });
}
