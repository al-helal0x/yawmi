// OWNER: Member 5
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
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
