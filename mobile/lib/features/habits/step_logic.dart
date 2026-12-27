// OWNER: Member 5 (round M). Pure routine math (contracts/routine_insights.md §2); test_vectors/round_m.json judges.
// Integers only. Dates are walked in UTC so a daylight-saving change never skips or repeats a day.
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';

class StepRow {
  const StepRow({required this.id, required this.at, required this.state});
  final String id;
  final String at;
  final String state;
}

class RoutineDay {
  const RoutineDay(
      {this.due = false, this.steps = const [], this.current, this.leftMin, this.done = 0, this.total = 0, this.end = '00:00'});
  final bool due;
  final List<StepRow> steps;
  final String? current;
  final int? leftMin;
  final int done;
  final int total;
  final String end;
}

class RoutineWeekDay {
  const RoutineWeekDay({required this.date, required this.done, required this.total});
  final String date;
  final int done;
  final int total;
}

DateTime _date(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

int _minutesOf(String hhmm) {
  final p = hhmm.split(':').map(int.parse).toList();
  return p[0] * 60 + p[1];
}

/// Wraps after midnight.
String _hhmm(int minutes) {
  final m = minutes % 1440;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}

bool _due(StepList list, DateTime d) =>
    list.active &&
    list.deletedAt == null &&
    !d.isBefore(_date(list.startDate)) &&
    list.daysMask & (1 << (d.weekday - 1)) != 0;

/// step id -> state. Several live rows: the latest updated_at wins, then the larger id.
Map<String, String> _states(StepList list, List<StepLog> logs, String dateIso) {
  final best = <String, StepLog>{};
  for (final log in logs) {
    if (log.listId != list.id || log.date != dateIso || log.deletedAt != null) continue;
    final current = best[log.stepId];
    if (current == null) {
      best[log.stepId] = log;
      continue;
    }
    final newer = log.updatedAt.compareTo(current.updatedAt);
    if (newer > 0 || (newer == 0 && log.id.compareTo(current.id) > 0)) best[log.stepId] = log;
  }
  return {for (final log in best.values) log.stepId: log.state};
}

/// [now]: 'HH:MM' on that date, or null.
RoutineDay routineDay(StepList list, List<StepLog> logs, String dateIso, String? now) {
  final states = _states(list, logs, dateIso);
  final items = (list.steps['items'] as List<dynamic>?) ?? const <dynamic>[];
  final steps = <StepRow>[];
  String? current;
  int? leftMin;
  var done = 0;
  var start = _minutesOf(list.startTime);
  for (final raw in items) {
    final item = raw as Map;
    final id = item['id'] as String;
    final end = start + (item['minutes'] as num).toInt();
    final state = states[id] ?? 'none';
    steps.add(StepRow(id: id, at: _hhmm(start), state: state));
    if (state == 'done') done++;
    if (state == 'none' && current == null) {
      current = id;
      if (now != null) {
        final at = _minutesOf(now);
        if (at >= start && at < end) leftMin = end - at;
      }
    }
    start = end;
  }
  return RoutineDay(
    due: _due(list, _date(dateIso)),
    steps: steps,
    current: current,
    leftMin: leftMin,
    done: done,
    total: steps.length,
    end: _hhmm(start),
  );
}

/// The due days of the current week, up to today.
List<RoutineWeekDay> routineWeek(StepList list, List<StepLog> logs, String todayIso, int weekStartIso) {
  final today = _date(todayIso);
  final back = (today.weekday - weekStartIso) % 7;
  final out = <RoutineWeekDay>[];
  for (var i = back; i >= 0; i--) {
    final d = DateTime.utc(today.year, today.month, today.day - i);
    if (!_due(list, d)) continue;
    final iso = toIsoDate(d);
    final day = routineDay(list, logs, iso, null);
    out.add(RoutineWeekDay(date: iso, done: day.done, total: day.total));
  }
  return out;
}
