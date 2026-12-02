// OWNER: Member 5. Imports sleep from Health Connect (Android) / HealthKit (iOS) -> SleepLog(source: watch).
// init* never throws: denied permission, simulators and missing Health Connect all end quietly.
import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'sleep_logic.dart';

const String kPrefsHealthAsked = 'health_sleep_asked';
const int kSyncDays = 7;

bool get _supported =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

List<HealthDataType> get _types => defaultTargetPlatform == TargetPlatform.iOS
    ? const [HealthDataType.SLEEP_ASLEEP] // segments; merged into nights by mergeSessions
    : const [HealthDataType.SLEEP_SESSION];

enum HealthAccess { granted, denied, unsupported }

final Health _health = Health();
bool _configured = false;

Future<void> _configure() async {
  if (_configured) return;
  await _health.configure();
  _configured = true;
}

/// Asks the user for read access to sleep data (called from the sleep page button).
Future<HealthAccess> requestHealthSleepAccess() async {
  if (!_supported) return HealthAccess.unsupported;
  try {
    await _configure();
    final ok = await _health.requestAuthorization(_types, permissions: const [HealthDataAccess.READ]);
    return ok ? HealthAccess.granted : HealthAccess.denied;
  } catch (_) {
    return HealthAccess.unsupported;
  }
}

Future<bool> _hasAccess() async {
  try {
    await _configure();
    return await _health.hasPermissions(_types, permissions: const [HealthDataAccess.READ]) ?? false;
  } catch (_) {
    return false;
  }
}

/// Runs at every app start. Asks for permission only once automatically; afterwards use the button.
Future<void> initHealthSleepSync() async {
  try {
    if (!_supported) return;
    var granted = await _hasAccess();
    if (!granted) {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(kPrefsHealthAsked) ?? false) return;
      await prefs.setBool(kPrefsHealthAsked, true);
      granted = (await requestHealthSleepAccess()) == HealthAccess.granted;
    }
    if (granted) await runHealthSleepSyncOnce();
  } catch (_) {
    // optional feature
  }
}

/// One sync pass over the last [kSyncDays] days. Returns how many nights were created/updated.
/// Also the entry point for M4's workmanager task `yawmi.sleep.sync` (after bootstrapRepos()).
Future<int> runHealthSleepSyncOnce() async {
  try {
    if (!_supported || !await _hasAccess()) return 0;
    final now = DateTime.now();
    final points = await _health.getHealthDataFromTypes(
      types: _types,
      startTime: now.subtract(const Duration(days: kSyncDays)),
      endTime: now,
    );
    final sessions = mergeSessions([for (final p in points) SleepSession(p.dateFrom, p.dateTo)]);
    final repo = repoOf<SleepLog>();
    final plan = planSleepSync(await repo.list(), sessions);
    for (final s in plan.create) {
      await repo.upsert(SleepLog.create(sleepStart: s.start, sleepEnd: s.end, source: SleepSource.watch));
    }
    for (final (log, s) in plan.update) {
      await repo.upsert(log.copyWithJson({'sleep_end': s.end.toUtc().toIso8601String()}));
    }
    return plan.create.length + plan.update.length;
  } catch (_) {
    return 0;
  }
}
