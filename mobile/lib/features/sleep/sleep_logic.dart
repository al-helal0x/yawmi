// OWNER: Member 5. Pure sleep helpers: merging watch sessions, de-duplicated sync plan, stats.
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';

class SleepSession {
  const SleepSession(this.start, this.end);
  final DateTime start;
  final DateTime end;
  int get minutes => end.difference(start).inMinutes;
}

/// Watches report a night as several segments. Segments whose gap is <= [maxGap] become one night;
/// nights shorter than [minLength] or longer than 16 h are dropped.
List<SleepSession> mergeSessions(
  List<SleepSession> raw, {
  Duration maxGap = const Duration(minutes: 60),
  Duration minLength = const Duration(minutes: 30),
}) {
  final valid = raw.where((s) => s.end.isAfter(s.start)).toList()..sort((a, b) => a.start.compareTo(b.start));
  final merged = <SleepSession>[];
  for (final s in valid) {
    if (merged.isNotEmpty && s.start.difference(merged.last.end) <= maxGap) {
      final last = merged.removeLast();
      merged.add(SleepSession(last.start, s.end.isAfter(last.end) ? s.end : last.end));
    } else {
      merged.add(s);
    }
  }
  return merged.where((s) => s.end.difference(s.start) >= minLength && s.end.difference(s.start) <= const Duration(hours: 16)).toList();
}

bool _sameMinute(DateTime a, DateTime b) =>
    a.toUtc().millisecondsSinceEpoch ~/ 60000 == b.toUtc().millisecondsSinceEpoch ~/ 60000;

class SleepSyncPlan {
  const SleepSyncPlan({required this.create, required this.update});
  final List<SleepSession> create;
  final List<(SleepLog, SleepSession)> update;
}

/// No duplicates: the unique key of a watch log is `sleep_start` (to the minute).
/// An existing watch log with the same start is updated only if its end changed; a manual log that
/// already covers most of the session is left alone.
SleepSyncPlan planSleepSync(List<SleepLog> existing, List<SleepSession> sessions) {
  final live = existing.where((l) => l.deletedAt == null).toList();
  final create = <SleepSession>[];
  final update = <(SleepLog, SleepSession)>[];
  for (final s in sessions) {
    final match = live.where((l) => l.source.wire == 'watch' && _sameMinute(l.sleepStart, s.start)).toList();
    if (match.isNotEmpty) {
      if (!_sameMinute(match.first.sleepEnd, s.end)) update.add((match.first, s));
      continue;
    }
    final coveredByManual = live.where((l) => l.source.wire == 'manual').any((l) {
      final from = l.sleepStart.isAfter(s.start) ? l.sleepStart : s.start;
      final to = l.sleepEnd.isBefore(s.end) ? l.sleepEnd : s.end;
      final overlap = to.difference(from).inMinutes;
      return overlap > 0 && overlap * 2 >= s.minutes;
    });
    if (!coveredByManual) create.add(s);
  }
  return SleepSyncPlan(create: create, update: update);
}

class NightPoint {
  const NightPoint(this.date, this.minutes);
  final DateTime date; // local midnight of the wake-up day
  final int minutes;
}

int sleepMinutes(SleepLog l) => l.sleepEnd.difference(l.sleepStart).inMinutes;

/// Total sleep per wake-up day for the last [days] days ending at [today] (inclusive), oldest first.
List<NightPoint> lastNights(List<SleepLog> logs, {int days = 14, required DateTime today}) {
  final first = DateTime(today.year, today.month, today.day - (days - 1));
  final totals = <String, int>{};
  for (final l in logs.where((l) => l.deletedAt == null)) {
    final k = toIsoDate(l.sleepEnd.toLocal());
    totals[k] = (totals[k] ?? 0) + sleepMinutes(l);
  }
  return [
    for (var i = 0; i < days; i++)
      () {
        final d = DateTime(first.year, first.month, first.day + i);
        return NightPoint(d, totals[toIsoDate(d)] ?? 0);
      }(),
  ];
}

/// Latest night by wake-up time.
SleepLog? lastNight(List<SleepLog> logs) {
  final live = logs.where((l) => l.deletedAt == null).toList();
  if (live.isEmpty) return null;
  live.sort((a, b) => b.sleepEnd.compareTo(a.sleepEnd));
  return live.first;
}

/// Minutes between Fajr and waking up (positive = woke up after Fajr, negative = before it).
int minutesAfterFajr(SleepLog log, String fajrHHmm) {
  final wake = log.sleepEnd.toLocal();
  final fajr = hhmmOn(toIsoDate(wake), fajrHHmm);
  return wake.difference(fajr).inMinutes;
}

String formatDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m د';
  if (m == 0) return '$h س';
  return '$h س $m د';
}

String hhmm(DateTime d) {
  final l = d.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}
