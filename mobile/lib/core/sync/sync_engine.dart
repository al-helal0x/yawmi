// OWNER: Member 4. Sync engine for the phone (contracts/sync_protocol.md).
//
//  * push (FK order) then pull, via the pure-Dart [SyncCore] on top of the local SQLite database;
//  * triggers: app start, sign-in, app resume, 2 s after a local write (debounce), every 15 minutes
//    (foreground timer + Android workmanager), Supabase Realtime events, retry with back-off when offline;
//  * Demo mode (`kIsDemo`) or no SQLite: nothing runs.
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import '../../app/env.dart';
import '../../shared/registry.dart';
import '../db/local_database.dart';
import '../../features/places/geofence_service.dart' show runGeofenceCheckOnce;
import '../../features/trips/trip_tracker.dart' show initTripTracking, isTripTrackingEnabled;
import '../db/repo_bootstrap.dart' show bootstrapRepos, localDatabase;
import 'supabase_remote.dart';
import 'sync_core.dart';

export 'sync_core.dart' show SyncStatus;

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

  /// Last error message (for a debug/status screen); null when the last run succeeded.
  String? lastError;
  DateTime? lastSyncedAt;

  SyncCore? _core;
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
  RealtimeChannel? _channel;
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

  /// Serialises every access to the database/remote (full runs and single-table pulls).
  Future<T> _exclusive<T>(Future<T> Function() f) {
    final c = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        c.complete(await f());
      } catch (e, st) {
        c.completeError(e, st);
      }
    });
    return c.future;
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
    try {
      do {
        _runAgain = false;
        await _exclusive(() => core.run());
      } while (_runAgain);
      lastError = null;
      lastSyncedAt = DateTime.now();
      _retryStep = 0;
      _set(SyncStatus.idle);
    } on SyncOfflineException catch (e) {
      lastError = e.toString();
      _set(SyncStatus.offline);
      _scheduleRetry();
    } on SyncPartialFailure catch (e) {
      lastError = e.toString();
      _set(SyncStatus.error);
      _scheduleRetry();
    } catch (e) {
      lastError = e.toString();
      _set(SyncStatus.error);
      _scheduleRetry();
    }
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
    if (_channel != null) return;
    try {
      final ch = Supabase.instance.client.channel('yawmi-sync');
      for (final t in kSyncTables) {
        ch.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: t,
          callback: (_) => _pullSoon(t),
        );
      }
      ch.subscribe();
      _channel = ch;
    } catch (e) {
      debugPrint('sync: realtime unavailable ($e)');
    }
  }

  void _unsubscribeRealtime() {
    final ch = _channel;
    _channel = null;
    if (ch != null) {
      try {
        unawaited(Supabase.instance.client.removeChannel(ch));
      } catch (_) {}
    }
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
    LocalDatabase? db;
    try {
      WidgetsFlutterBinding.ensureInitialized();
      if (kIsDemo) return true;
      await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
      final client = Supabase.instance.client;
      if (client.auth.currentSession == null) return true;
      db = await LocalDatabase.open();
      await SyncCore(store: db, remote: SupabaseSyncRemote(client)).run();
    } catch (e) {
      debugPrint('background sync failed: $e');
    } finally {
      await db?.close();
    }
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
