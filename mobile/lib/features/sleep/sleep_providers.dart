// OWNER: Member 5
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../settings/settings_providers.dart' show effectiveSettingsProvider;
import '../../shared/time_utils.dart';
import '../prayer/prayer_providers.dart' show prayerDayProvider;
import 'prayer_lookup.dart';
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

class SleepAdherenceView {
  const SleepAdherenceView({required this.window, required this.from, required this.hasTarget, required this.anchored, required this.fixedClock, required this.tolerance});
  final Adherence window;
  final DateTime from;
  final bool hasTarget;
  /// Bedtime anchored to a prayer: the target moves every night, so the chart axis shows minutes, not a clock.
  final bool anchored;
  /// Fixed bedtime clock ('HH:MM') used to label the chart axis; null when anchored.
  final String? fixedClock;
  final int tolerance;
}

/// Adherence of the last 14 nights ending today (the card + chart on the sleep page). Rule S: anchored targets use
/// the prayer times of each night.
final sleepAdherenceProvider = FutureProvider.autoDispose<SleepAdherenceView>((ref) async {
  final settings = ref.watch(effectiveSettingsProvider);
  final logs = await ref.watch(sleepLogsProvider.future);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final from = DateTime(today.year, today.month, today.day - 13);
  final anchored = settings.bedtimePrayer != null || settings.wakePrayer != null;
  final lookup = await loadPrayerLookup(
    needed: anchored,
    from: DateTime(from.year, from.month, from.day - 1),
    to: DateTime(today.year, today.month, today.day + 1),
    fetch: (iso) => ref.watch(prayerDayProvider(iso).future),
  );
  final full = sleepAdherence(settings, logs, prayer: lookup);
  final window = adherenceInRange(full, toIsoDate(from), toIsoDate(today),
      hasBedtime: hasBedtimeTarget(settings), hasWake: hasWakeTarget(settings));
  return SleepAdherenceView(
    window: window,
    from: from,
    hasTarget: hasBedtimeTarget(settings),
    anchored: settings.bedtimePrayer != null,
    fixedClock: settings.bedtimePrayer != null ? null : settings.targetBedtime,
    tolerance: settings.bedtimeToleranceMin,
  );
});
