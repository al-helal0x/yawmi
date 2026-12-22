// OWNER: Member 4. Sync reliability (contracts/phase4_field.md §9, phone part). Pure Dart: no Flutter, no Supabase types, so the
// watchdog, the error classes, the auth policy, the Realtime re-subscribe loop and the event log are unit-tested without a network.
import 'dart:async';

import 'sync_core.dart';

/// A sync run that lasts longer than this is left behind (it never blocks the next one).
const Duration kSyncWatchdog = Duration(minutes: 3);

/// Delays before re-subscribing to Realtime: 5 s, 15 s, then 60 s for every later try.
const List<Duration> kRealtimeResubscribeDelays = [Duration(seconds: 5), Duration(seconds: 15), Duration(seconds: 60)];

/// The event log keeps the newest entries only.
const int kSyncEventCapacity = 20;

class SyncWatchdogException implements Exception {
  SyncWatchdogException(this.limit);
  final Duration limit;
  @override
  String toString() => 'SyncWatchdogException(${limit.inSeconds}s)';
}

/// The refresh token is invalid or used up: the person has to sign in again (nothing is deleted).
class SyncSignInAgainException implements Exception {
  @override
  String toString() => 'SyncSignInAgainException';
}

/// Runs [run]; after [limit] it is abandoned (it may still end in the background) and [SyncWatchdogException] is thrown.
Future<T> withWatchdog<T>(Future<T> Function() run, {Duration limit = kSyncWatchdog}) => run().timeout(limit, onTimeout: () => throw SyncWatchdogException(limit));

// ------------------------------------------------------------------ classifying errors

/// True when a PostgREST / HTTP answer means "the session is not accepted" (expired or invalid JWT).
bool isAuthFailure({String? code, String? message, int? status}) {
  if (status == 401) return true;
  final c = (code ?? '').toUpperCase();
  if (c == 'PGRST301' || c == 'PGRST303') return true;
  final m = (message ?? '').toLowerCase();
  return m.contains('jwt expired') || m.contains('invalid jwt') || m.contains('jwt is expired');
}

/// True when refreshing the session failed because the refresh token itself is no longer valid.
bool isInvalidRefreshToken({String? code, String? message}) {
  final c = (code ?? '').toLowerCase();
  if (c == 'refresh_token_not_found' || c == 'refresh_token_already_used' || c == 'invalid_refresh_token' || c == 'session_not_found') return true;
  final m = (message ?? '').toLowerCase();
  return m.contains('refresh token') && (m.contains('invalid') || m.contains('not found') || m.contains('already used') || m.contains('revoked'));
}

/// The auth policy: on an auth failure, refresh the session ONCE and retry the operation ONCE.
/// [refresh] throws [SyncOfflineException] (no network: the status is "offline", not an error) or
/// [SyncSignInAgainException] (invalid refresh token). A second auth failure is raised as it is.
Future<T> withAuthRetry<T>(Future<T> Function() op, Future<void> Function() refresh) async {
  try {
    return await op();
  } on SyncAuthException {
    await refresh();
    return op();
  }
}

// ------------------------------------------------------------------ the event log

const String kEvOk = 'ok';
const String kEvOffline = 'offline';
const String kEvAuth = 'auth';
const String kEvSignInAgain = 'sign_in_again';
const String kEvWatchdog = 'watchdog';
const String kEvRemoteError = 'remote_error';
const String kEvPartial = 'partial';
const String kEvError = 'error';
const String kEvRealtimeDown = 'realtime_down';
const String kEvRealtimeUp = 'realtime_up';

/// One line of the log. NEVER row content, e-mail, tokens or coordinates: only time, kind, table, a short code and the duration.
class SyncEvent {
  SyncEvent({required this.at, required this.kind, this.table, this.code, this.durationMs = 0, this.count = 1});
  DateTime at;
  final String kind;
  final String? table;
  final String? code;
  int durationMs;

  /// The same event repeated in a row (e.g. offline retries) is one line with a count.
  int count;

  bool sameAs(SyncEvent o) => kind == o.kind && table == o.table && code == o.code;

  Map<String, dynamic> toJson() => {'at': at.toUtc().toIso8601String(), 'kind': kind, 'table': table, 'code': code, 'ms': durationMs, 'count': count};
}

final RegExp _safeCode = RegExp(r'^[A-Za-z0-9_.\-]{1,24}$');
final RegExp _safeTable = RegExp(r'^[a-z_]{1,32}$');

/// A code is kept only when it looks like a code (PostgREST `23505`, `PGRST301`, `timedOut`...); anything else is dropped.
String? safeCode(String? raw) => raw != null && _safeCode.hasMatch(raw) ? raw : null;
String? safeTable(String? raw) => raw != null && _safeTable.hasMatch(raw) ? raw : null;

class SyncEventLog {
  SyncEventLog({this.capacity = kSyncEventCapacity});
  final int capacity;
  final List<SyncEvent> _events = [];

  /// Oldest first.
  List<SyncEvent> get events => List.unmodifiable(_events);

  void add(SyncEvent e) {
    final cleaned = SyncEvent(at: e.at, kind: e.kind, table: safeTable(e.table), code: safeCode(e.code), durationMs: e.durationMs, count: e.count);
    if (_events.isNotEmpty && _events.last.sameAs(cleaned)) {
      final last = _events.last;
      last.count += cleaned.count;
      last.at = cleaned.at;
      last.durationMs = cleaned.durationMs;
      return;
    }
    _events.add(cleaned);
    while (_events.length > capacity) {
      _events.removeAt(0);
    }
  }

  /// The text the owner pastes to the manager: the log, the app version and the platform. Nothing else.
  String diagnostics({required String appVersion, required String platform, required DateTime now}) {
    final b = StringBuffer()
      ..writeln('yawmi sync diagnostics')
      ..writeln('app: $appVersion')
      ..writeln('platform: $platform')
      ..writeln('at: ${now.toUtc().toIso8601String()}')
      ..writeln('events (oldest first):');
    for (final e in _events) {
      b.writeln([
        e.at.toUtc().toIso8601String(),
        e.kind,
        e.table ?? '-',
        e.code ?? '-',
        '${e.durationMs}ms',
        if (e.count > 1) 'x${e.count}',
      ].join(' '));
    }
    return b.toString();
  }
}

String? _tokenAfterColon(String s) {
  // "SyncRemoteException(goals): 23505 duplicate ..." -> 23505
  final i = s.indexOf('): ');
  if (i < 0) return null;
  final rest = s.substring(i + 3).trim();
  final first = rest.split(RegExp(r'\s+')).first;
  return safeCode(first);
}

String? _tableOf(String s) {
  final m = RegExp(r'\(([a-z_]+)\)').firstMatch(s);
  return m == null ? null : safeTable(m.group(1));
}

/// The log lines of a failed run (a partial failure gives one line per failing table, at most three).
List<SyncEvent> eventsForError(Object error, {required DateTime at, int durationMs = 0}) {
  SyncEvent one(String kind, {String? table, String? code}) => SyncEvent(at: at, kind: kind, table: table, code: code, durationMs: durationMs);
  if (error is SyncOfflineException) return [one(kEvOffline)];
  if (error is SyncSignInAgainException) return [one(kEvSignInAgain)];
  if (error is SyncAuthException) return [one(kEvAuth, table: error.table)];
  if (error is SyncWatchdogException) return [one(kEvWatchdog)];
  if (error is TimeoutException) return [one(kEvOffline, code: 'timeout')];
  if (error is SyncRemoteException) return [one(kEvRemoteError, table: error.table, code: _tokenAfterColon('(${error.table}): ${error.message}'))];
  if (error is SyncPartialFailure) {
    return [
      for (final s in error.errors.take(3)) one(kEvRemoteError, table: _tableOf(s), code: _tokenAfterColon(s)),
    ];
  }
  return [one(kEvError, code: 'unknown')];
}

// ------------------------------------------------------------------ Realtime supervision

/// Keeps the Realtime subscription alive. The channel is created by [subscribe] (it reports its status as the name of
/// `RealtimeSubscribeStatus`: subscribed / channelError / closed / timedOut). When it drops: log it, re-subscribe after
/// 5 s, 15 s, then every 60 s; when it is back: log it and pull everything once (events may have been missed).
class RealtimeSupervisor {
  RealtimeSupervisor({
    required this.subscribe,
    required this.unsubscribe,
    required this.fullPull,
    required this.log,
    Timer Function(Duration, void Function())? schedule,
    this.delays = kRealtimeResubscribeDelays,
    DateTime Function()? clock,
  })  : _schedule = schedule ?? Timer.new,
        _clock = clock ?? DateTime.now;

  /// Creates and subscribes a channel; [onStatus] receives (statusName, error). Returns a handle for [unsubscribe].
  final Object Function(void Function(String status, Object? error) onStatus) subscribe;
  final void Function(Object handle) unsubscribe;
  final void Function() fullPull;
  final void Function(SyncEvent event) log;
  final List<Duration> delays;
  final Timer Function(Duration, void Function()) _schedule;
  final DateTime Function() _clock;

  Object? _handle;
  Timer? _timer;
  bool _stopped = true;
  bool _down = false;
  int _attempt = 0;
  int _generation = 0;

  bool get isDown => _down;
  int get attempts => _attempt;

  void start() {
    if (!_stopped) return;
    _stopped = false;
    _connect();
  }

  void stop() {
    _stopped = true;
    _generation++;
    _timer?.cancel();
    _timer = null;
    _drop();
  }

  void _drop() {
    final h = _handle;
    _handle = null;
    if (h != null) {
      try {
        unsubscribe(h);
      } catch (_) {}
    }
  }

  void _connect() {
    final gen = ++_generation; // callbacks of an older channel are ignored
    try {
      _handle = subscribe((status, error) => _onStatus(gen, status));
    } catch (_) {
      _onStatus(gen, 'channelError');
    }
  }

  void _onStatus(int gen, String status) {
    if (_stopped || gen != _generation) return;
    if (status == 'subscribed') {
      final wasDown = _down;
      _down = false;
      _attempt = 0;
      if (wasDown) {
        log(SyncEvent(at: _clock(), kind: kEvRealtimeUp));
        fullPull();
      }
      return;
    }
    if (status == 'channelError' || status == 'closed' || status == 'timedOut') {
      if (!_down) {
        _down = true;
        log(SyncEvent(at: _clock(), kind: kEvRealtimeDown, code: status));
      }
      _scheduleResubscribe();
    }
  }

  void _scheduleResubscribe() {
    if (_timer != null) return;
    final i = _attempt < delays.length ? _attempt : delays.length - 1;
    _attempt++;
    _timer = _schedule(delays[i], () {
      _timer = null;
      if (_stopped) return;
      _drop();
      _connect();
    });
  }
}
