// OWNER: Member 5 (round M). Reading and writing routine lists and step states through the repos. No widgets.
import '../../shared/models/models.dart';
import '../../shared/repo.dart';

typedef StepItem = ({String id, String title, int minutes});

/// The steps of a list, in order.
List<StepItem> stepItems(StepList list) {
  final items = (list.steps['items'] as List<dynamic>?) ?? const <dynamic>[];
  return [
    for (final raw in items)
      (
        id: (raw as Map)['id'] as String,
        title: raw['title'] as String,
        minutes: (raw['minutes'] as num).toInt(),
      ),
  ];
}

/// Live lists by sort_order then id.
List<StepList> listedRoutines(List<StepList> lists) => lists.where((l) => l.deletedAt == null).toList()
  ..sort((a, b) {
    final order = a.sortOrder.compareTo(b.sortOrder);
    return order != 0 ? order : a.id.compareTo(b.id);
  });

/// The governing row of (list, step, day): the latest updated_at, then the larger id.
StepLog? governingStepLog(List<StepLog> logs, String listId, String stepId, String date) {
  StepLog? best;
  for (final log in logs) {
    if (log.listId != listId || log.stepId != stepId || log.date != date || log.deletedAt != null) continue;
    if (best == null) {
      best = log;
      continue;
    }
    final newer = log.updatedAt.compareTo(best.updatedAt);
    if (newer > 0 || (newer == 0 && log.id.compareTo(best.id) > 0)) best = log;
  }
  return best;
}

final Map<String, Future<void>> _pending = {};

/// Writes [state] ('done', 'skipped' or 'none') to the governing row, creating it if there is none.
/// Writes to the same (list, step, day) run one after another, so quick taps never create two rows.
Future<void> setStepState(String listId, String stepId, String date, String state) {
  final key = '$listId|$stepId|$date';
  final previous = _pending[key];
  Future<void> write() async {
    if (previous != null) {
      try {
        await previous;
      } catch (_) {} // the earlier caller already got that error
    }
    final repo = repoOf<StepLog>();
    final row = governingStepLog(await repo.list(), listId, stepId, date);
    await repo.upsert(row == null
        ? StepLog.create(listId: listId, stepId: stepId, date: date, state: state)
        : row.copyWithJson({'state': state}));
  }

  final run = write();
  _pending[key] = run;
  return run.whenComplete(() {
    if (identical(_pending[key], run)) _pending.remove(key);
  });
}

/// '06:30' -> '6:30'.
String shortTime(String hhmm) => hhmm.startsWith('0') ? hhmm.substring(1) : hhmm;
