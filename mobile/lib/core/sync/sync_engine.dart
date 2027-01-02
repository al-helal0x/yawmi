// OWNER: Member 4. Sync engine for the phone (contracts/sync_protocol.md).
//
//  * push (FK order) then pull, via the pure-Dart [SyncCore] on top of the local SQLite database;
//  * triggers: app start, sign-in, app resume, 2 s after a local write (debounce), every 15 minutes
//    (foreground timer + Android workmanager), Supabase Realtime events, retry with back-off when offline;
//  * Demo mode (`kIsDemo`) or no SQLite: nothing runs.
import 'dart:async';
import 'dart:io' show Platform, SocketException;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import '../../app/env.dart';
import '../../shared/registry.dart';
import '../notifications/notification_service.dart' show initNotifications;
import '../db/local_database.dart';
import '../../features/ideas/idea_reminders.dart' show rescheduleIdeaReminders; // Member 5 owns it; we only call it
import '../../features/places/geofence_service.dart' show runGeofenceCheckOnce;
import '../../features/trips/trip_tracker.dart' show initTripTracking, isTripTrackingEnabled;
import '../db/repo_bootstrap.dart' show bootstrapRepos, localDatabase;
import 'after_ideas_pull.dart';
import 'supabase_remote.dart';
import 'sync_core.dart';
import 'sync_reliability.dart';
import 'sync_v2.dart';

export 'sync_core.dart' show SyncStatus;
export 'sync_reliability.dart' show SyncEvent, SyncEventLog;
export 'sync_v2.dart' show SyncConflict, kKeepMine, kKeepTheirs;

const _kBackgroundTask = 'yawmiSync';

/// Workmanager task name of the geofence check (Member 5's `runGeofenceCheckOnce`).
const kGeofenceTask = 'yawmi.geofence.check';
const _kGeofenceUniqueName = 'yawmi-geofence';
bool _workmanagerReady = false;

Future<bool> _ensureWorkmanager() async {
  if (_workmanagerReady) return true;
  try {
    if (!Platform.isAndroid) return false;
    await Workmanager().initialize(syncCallbackDispatcher, isInDebugMode: false);
    _workmanagerReady = true;
  } catch (e) {
    debugPrint('workmanager unavailable: $e');
  }
  return _workmanagerReady;
}

/// Registers (or cancels) the 15-minute background geofence check. Tied to the trip-tracking setting
/// (`tracking_enabled`, off by default): nothing is scheduled while tracking is off. Android only; NOT tested on a
/// real device.
Future<void> updateGeofenceBackground(bool trackingEnabled) async {
  try {
    if (!await _ensureWorkmanager()) return;
    if (trackingEnabled) {
      await Workmanager().registerPeriodicTask(
        _kGeofenceUniqueName,
        kGeofenceTask,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingWorkPolicy.keep,
      );
    } else {
      await Workmanager().cancelByUniqueName(_kGeofenceUniqueName);
    }
  } catch (e) {
    debugPrint('geofence background task not updated ($e)');
  }
}

/// Current sync status. A StreamProvider: read it with `ref.watch(syncStatusProvider).valueOrNull ?? SyncStatus.idle`.
final syncStatusProvider = StreamProvider<SyncStatus>((ref) async* {
  yield SyncEngine.instance.status;
  yield* SyncEngine.instance.statusStream;
});

/// Rows waiting for the person's choice. Read again on app resume: the background run does not notify this isolate.
final syncConflictsProvider = StreamProvider<List<SyncConflict>>((ref) {
  final db = localDatabase;
  return db == null ? Stream.value(const <SyncConflict>[]) : db.watchConflicts();
});

/// Called once by `bootstrapApp()`. Does nothing in Demo mode.
void startSyncEngine() => SyncEngine.instance.start();

/// Runs a sync cycle now (no-op in Demo / when signed out).
Future<void> syncNow() => SyncEngine.instance.syncNow();

class SyncEngine with WidgetsBindingObserver {
  SyncEngine._();
  static final SyncEngine instance = SyncEngine._();

  final StreamController<SyncStatus> _statusCtrl = StreamController<SyncStatus>.broadcast();
  SyncStatus _status = SyncStatus.idle;
  SyncStatus get status => _status;
  Stream<SyncStatus> get statusStream => _statusCtrl.stream;

  /// Last error message (for a debug screen only: it may carry server text, so it is never copied into the diagnostics).
  String? lastError;
  DateTime? lastSyncedAt;

  /// The last 20 events (time, kind, table, code, duration: never row content, e-mail, tokens or coordinates).
  final SyncEventLog eventLog = SyncEventLog();

  /// True while the refresh token is no longer valid: the person has to sign in again (nothing is deleted).
  bool needsSignIn = false;

  void _log(SyncEvent e) => eventLog.add(e);

  /// Rows waiting to be sent, per table (only tables with something).
  Future<Map<String, int>> unsentCounts() async => await localDatabase?.dirtyCounts() ?? const <String, int>{};

  /// Applies the person's choice. False = the row changed since it was shown: nothing was done.
  Future<bool> resolveConflict(SyncConflict shown, String choice) async {
    final done = await localDatabase?.resolveConflict(shown, choice) ?? false;
    // the server's version of an idea may carry another reminder time
    if (done && shown.table == 'ideas' && choice == kKeepTheirs) unawaited(_afterIdeasPull.run({'ideas'}));
    return done;
  }

  SyncCore? _core;
  final AfterIdeasPull _afterIdeasPull = AfterIdeasPull(rescheduleIdeaReminders);
  bool _started = false;
  bool _runAgain = false;
  bool _foreground = true;
  Future<void> _lock = Future<void>.value();
  Timer? _debounce;
  Timer? _retry;
  Timer? _periodic;
  Timer? _poll;
  int _retryStep = 0;
  StreamSubscription<String>? _writesSub;
  StreamSubscription<AuthState>? _authSub;
  RealtimeSupervisor? _realtime;
  final Map<String, Timer> _pullDebounce = {};

  bool get _signedIn {
    try {
      return Supabase.instance.client.auth.currentSession != null;
    } catch (_) {
      return false;
    }
  }

  void _set(SyncStatus s) {
    if (_status == s) return;
    _status = s;
    if (!_statusCtrl.isClosed) _statusCtrl.add(s);
  }

  void start() {
    if (kIsDemo || _started) return;
    final LocalDatabase? db = localDatabase;
    if (db == null) return; // SQLite unavailable: memory repos, nothing to sync
    _started = true;
    final client = Supabase.instance.client;
    _core = SyncCore(store: db, remote: SupabaseSyncRemote(client));

    _writesSub = db.localWrites.listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), () => unawaited(syncNow()));
    });
    WidgetsBinding.instance.addObserver(this);
    _authSub = client.auth.onAuthStateChange.listen((data) {
      switch (data.event) {
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.initialSession:
          if (data.session != null) _onSignedIn();
          break;
        case AuthChangeEvent.signedOut:
          _onSignedOut();
          break;
        default:
          break;
      }
    });
    _periodic = Timer.periodic(const Duration(minutes: 15), (_) => unawaited(syncNow()));
    // Safety net in case Realtime is blocked: light foreground polling.
    _poll = Timer.periodic(const Duration(seconds: 60), (_) {
      if (_foreground) unawaited(syncNow());
    });
    if (_signedIn) _onSignedIn();
    unawaited(_registerBackgroundSync());
    unawaited(isTripTrackingEnabled().then(updateGeofenceBackground)); // tracking is off by default
  }

  void _onSignedIn() {
    _subscribeRealtime();
    unawaited(syncNow());
  }

  void _onSignedOut() {
    _unsubscribeRealtime();
    _retry?.cancel();
    _set(SyncStatus.idle);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) unawaited(syncNow());
  }

  /// Serialises every access to the database/remote (full runs and single-table pulls). A job that lasts more than the
  /// watchdog limit (3 minutes) is left behind: the error goes to the caller and the NEXT job is not blocked.
  Future<T> _exclusive<T>(Future<T> Function() f) {
    final c = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        c.complete(await withWatchdog(f));
      } catch (e, st) {
        c.completeError(e, st);
      }
    });
    return c.future;
  }

  /// Refreshes the session once (the auth policy). No network = offline (not an error); an invalid refresh token = sign in again.
  Future<void> _refreshSession() async {
    try {
      await Supabase.instance.client.auth.refreshSession();
    } on AuthRetryableFetchException catch (e) {
      throw SyncOfflineException(e);
    } on SocketException catch (e) {
      throw SyncOfflineException(e);
    } on TimeoutException catch (e) {
      throw SyncOfflineException(e);
    } on http.ClientException catch (e) {
      throw SyncOfflineException(e);
    } on AuthException catch (e) {
      if (isInvalidRefreshToken(message: e.message)) throw SyncSignInAgainException();
      throw SyncAuthException('auth', e.message);
    }
  }

  Future<void>? _currentRun;

  /// Runs a sync cycle. If one is already running, asks it to go once more and returns a future that completes
  /// when it is finished (so callers such as the login flow can really wait for the pull).
  Future<void> syncNow() {
    final core = _core;
    if (kIsDemo || core == null || !_signedIn) return Future<void>.value();
    final running = _currentRun;
    if (running != null) {
      _runAgain = true; // something changed while syncing: go once more
      return running;
    }
    return _currentRun = _runLoop(core).whenComplete(() => _currentRun = null);
  }

  Future<void> _runLoop(SyncCore core) async {
    _retry?.cancel();
    _set(SyncStatus.syncing);
    final watch = Stopwatch()..start();
    try {
      final changed = <String>{};
      do {
        _runAgain = false;
        final report = await _exclusive(() => withAuthRetry(() => core.run(), _refreshSession));
        changed.addAll(report.changedTables);
      } while (_runAgain);
      lastError = null;
      lastSyncedAt = DateTime.now();
      needsSignIn = false;
      _retryStep = 0;
      // a quiet run (nothing moved) is not an event: the log would fill with "ok" lines every minute
      if (changed.isNotEmpty) _log(SyncEvent(at: lastSyncedAt!, kind: kEvOk, table: changed.length == 1 ? changed.first : null, durationMs: watch.elapsedMilliseconds));
      _set(SyncStatus.idle);
    } on SyncOfflineException catch (e) {
      _failed(e, watch, SyncStatus.offline);
    } on SyncSignInAgainException catch (e) {
      needsSignIn = true;
      _failed(e, watch, SyncStatus.error, retry: false);
    } catch (e) {
      // SyncPartialFailure, SyncWatchdogException (left behind, repeated after the usual delay), anything else
      _failed(e, watch, SyncStatus.error);
    }
    // not awaited: callers wait for the sync, not for the reminders
    unawaited(_afterIdeasPull.run(core.pulledTables));
  }

  void _failed(Object e, Stopwatch watch, SyncStatus status, {bool retry = true}) {
    lastError = e.toString();
    for (final ev in eventsForError(e, at: DateTime.now(), durationMs: watch.elapsedMilliseconds)) {
      _log(ev);
    }
    _set(status);
    if (retry) _scheduleRetry();
  }

  void _scheduleRetry() {
    _retry?.cancel();
    const steps = [15, 30, 60, 120, 300]; // seconds
    final s = steps[_retryStep.clamp(0, steps.length - 1)];
    _retryStep++;
    _retry = Timer(Duration(seconds: s), () => unawaited(syncNow()));
  }

  // ---- Realtime (changes made on the web arrive within seconds while the app is open) ----

  void _subscribeRealtime() {
    if (_realtime != null) return;
    final client = Supabase.instance.client;
    // The supervisor re-subscribes (5 s, 15 s, then 60 s) when the channel drops, and pulls everything once it is back.
    _realtime = RealtimeSupervisor(
      subscribe: (onStatus) {
        final ch = client.channel('yawmi-sync');
        for (final t in kSyncTables) {
          ch.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: t,
            callback: (_) => _pullSoon(t),
          );
        }
        ch.subscribe((status, error) => onStatus(status.name, error));
        return ch;
      },
      unsubscribe: (handle) => unawaited(client.removeChannel(handle as RealtimeChannel)),
      fullPull: () => unawaited(syncNow()),
      log: _log,
    )..start();
  }

  void _unsubscribeRealtime() {
    _realtime?.stop();
    _realtime = null;
  }

  void _pullSoon(String table) {
    _pullDebounce[table]?.cancel();
    _pullDebounce[table] = Timer(const Duration(milliseconds: 600), () async {
      final core = _core;
      if (core == null || !_signedIn) return;
      try {
        await _exclusive(() => core.pullTable(table));
      } catch (_) {
        // offline / transient: the next full cycle will catch up
      }
      unawaited(_afterIdeasPull.run(core.pulledTables));
    });
  }

  // ---- Background (Android, every 15 minutes) ----

  Future<void> _registerBackgroundSync() async {
    try {
      if (!await _ensureWorkmanager()) return;
      await Workmanager().registerPeriodicTask(
        'yawmi-periodic-sync',
        _kBackgroundTask,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingWorkPolicy.keep,
      );
    } catch (e) {
      debugPrint('sync: background task not registered ($e)');
    }
  }

  Future<void> dispose() async {
    _debounce?.cancel();
    _retry?.cancel();
    _periodic?.cancel();
    _poll?.cancel();
    for (final t in _pullDebounce.values) {
      t.cancel();
    }
    await _writesSub?.cancel();
    await _authSub?.cancel();
    _unsubscribeRealtime();
    WidgetsBinding.instance.removeObserver(this);
    _started = false;
  }
}

/// Entry point of the background isolate (its own Supabase + SQLite instances; the session is restored
/// from local storage). Always returns true so a failing run is not retried in a tight loop.
@pragma('vm:entry-point')
void syncCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task == kGeofenceTask) return _runGeofenceTask();
    SyncCore? core;
    try {
      WidgetsFlutterBinding.ensureInitialized();
      if (kIsDemo) return true;
      await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
      final client = Supabase.instance.client;
      if (client.auth.currentSession == null) return true;
      final db = await LocalDatabase.open();
      core = SyncCore(store: db, remote: SupabaseSyncRemote(client));
      await core.run();
    } catch (e) {
      debugPrint('background sync failed: $e');
    }
    // The app, if still alive, sees no change on its next pull (the rows are already stored), so reschedule here.
    // Awaited: the process may end as soon as this task returns.
    if (core != null) {
      await AfterIdeasPull(() async {
        await bootstrapRepos();
        await initNotifications(askPermission: false); // no screen to ask on
        await rescheduleIdeaReminders();
      }).run(core.pulledTables);
    }
    // Do NOT close `db` here: the sqflite connection of `yawmi.db` is shared by path with the app (same native side), so closing it
    // in this isolate closes it under the running app, and every later sync fails with DatabaseException(database_closed).
    // The background process ends by itself and SQLite is crash-safe, so nothing leaks.
    return true;
  });
}

/// Background geofence check (task `yawmi.geofence.check`): only when trip tracking is on (default off). Needs its own
/// repos in this isolate, then Member 5's one-shot low-power fix. Never throws; always returns true.
Future<bool> _runGeofenceTask() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    if (kIsDemo) return true;
    if (!await isTripTrackingEnabled()) return true; // same key as the settings switch
    await bootstrapRepos();
    await initTripTracking();
    await runGeofenceCheckOnce();
  } catch (e) {
    debugPrint('background geofence check failed: $e');
  }
  return true;
}
