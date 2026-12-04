// OWNER: Member 5
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../settings/settings_providers.dart' show effectiveSettingsProvider;
import '../../shared/time_utils.dart';
import 'sleep_adherence.dart';
import 'sleep_logic.dart';

final sleepLogsProvider = StreamProvider<List<SleepLog>>((ref) => repoOf<SleepLog>().watch());
final prayerDaysProvider = StreamProvider<List<PrayerDay>>((ref) => repoOf<PrayerDay>().watch());

final nightsProvider = Provider<List<NightPoint>>((ref) {
  final logs = ref.watch(sleepLogsProvider).valueOrNull ?? const <SleepLog>[];
  return lastNights(logs, today: DateTime.now());
});

/// Fajr time ("HH:MM") stored for the wake-up day of [log], falling back to the nearest cached day.
String? fajrFor(SleepLog log, List<PrayerDay> days) {
  if (days.isEmpty) return null;
  final wake = log.sleepEnd.toLocal();
  final target = DateTime(wake.year, wake.month, wake.day);
  PrayerDay? best;
  Duration? bestDiff;
  for (final d in days) {
    final dt = DateTime.tryParse(d.date);
    if (dt == null) continue;
    final diff = dt.difference(target).abs();
    if (bestDiff == null || diff < bestDiff) {
      best = d;
      bestDiff = diff;
    }
  }
  if (best == null || bestDiff! > const Duration(days: 3)) return null;
  return best.fajr;
}

/// Adherence of the last 14 nights ending today (the card + chart on the sleep page).
final sleepAdherenceProvider = Provider<({Adherence window, DateTime from, bool hasTarget, String? target, int tolerance})>((ref) {
  final settings = ref.watch(effectiveSettingsProvider);
  final logs = ref.watch(sleepLogsProvider).valueOrNull ?? const <SleepLog>[];
  final full = sleepAdherence(settings, logs);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final from = DateTime(today.year, today.month, today.day - 13);
  final window = adherenceInRange(full, toIsoDate(from), toIsoDate(today),
      hasBedtime: settings.targetBedtime != null, hasWake: settings.targetWakeTime != null);
  return (window: window, from: from, hasTarget: settings.targetBedtime != null, target: settings.targetBedtime, tolerance: settings.bedtimeToleranceMin);
});
