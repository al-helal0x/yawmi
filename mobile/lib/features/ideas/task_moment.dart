// OWNER: Member 5. The "when?" of a task as a draft, the patch it writes, and batch creation (contracts/phase4_field.md
// section 8). Pure Dart: only the columns `remind_at`, `remind_prayer`, `remind_offset_min`, `remind_date`,
// `remind_before_min` and `group_name` are touched.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import 'task_reminders.dart';
import 'task_logic.dart' show todayIsoOf;

enum TaskMomentKind { none, prayer, at, date }

/// Presets of "remind me before" (minutes): 10 min, 1 hour, 1 day, 2 days, 1 week.
const List<int> kBeforePresets = [10, 60, 1440, 2880, 10080];

/// At most this many lines in one batch.
const int kBatchMaxTasks = 50;

class TaskDraft {
  const TaskDraft({
    this.kind = TaskMomentKind.none,
    this.prayer = PrayerName.fajr,
    this.offsetMin = 0,
    this.dateIso,
    this.at,
    this.before = const [],
    this.group,
  });

  final TaskMomentKind kind;
  final PrayerName prayer;
  final int offsetMin;

  /// 'YYYY-MM-DD' for `prayer` and `date`.
  final String? dateIso;

  /// Exact local time for `at`.
  final DateTime? at;
  final List<int> before;
  final String? group;

  TaskDraft copyWith({
    TaskMomentKind? kind,
    PrayerName? prayer,
    int? offsetMin,
    String? dateIso,
    bool clearDate = false,
    DateTime? at,
    bool clearAt = false,
    List<int>? before,
    String? group,
    bool clearGroup = false,
  }) =>
      TaskDraft(
        kind: kind ?? this.kind,
        prayer: prayer ?? this.prayer,
        offsetMin: offsetMin ?? this.offsetMin,
        dateIso: clearDate ? null : (dateIso ?? this.dateIso),
        at: clearAt ? null : (at ?? this.at),
        before: before ?? this.before,
        group: clearGroup ? null : (group ?? this.group),
      );

  bool get hasMoment => kind != TaskMomentKind.none;

  /// The moment has everything it needs (a date for `prayer`/`date`, a time for `at`).
  bool get isComplete {
    switch (kind) {
      case TaskMomentKind.none:
        return true;
      case TaskMomentKind.prayer:
      case TaskMomentKind.date:
        return dateIso != null;
      case TaskMomentKind.at:
        return at != null;
    }
  }

  /// Columns to write with `Idea.copyWithJson`. Without a moment there is nothing to remind about, so the lead times
  /// are cleared too. Lead times are sanitized, the group is normalized.
  Map<String, dynamic> toPatch() {
    final group = normalizeGroup(this.group);
    switch (kind) {
      case TaskMomentKind.none:
        return {
          'remind_at': null,
          'remind_prayer': null,
          'remind_offset_min': 0,
          'remind_date': null,
          'remind_before_min': <int>[],
          'group_name': group,
        };
      case TaskMomentKind.prayer:
        return {
          'remind_at': null,
          'remind_prayer': prayer.wire,
          'remind_offset_min': offsetMin,
          'remind_date': dateIso,
          'remind_before_min': sanitizeBefore(before),
          'group_name': group,
        };
      case TaskMomentKind.at:
        final l = at;
        return {
          'remind_at': l?.toUtc().toIso8601String(),
          'remind_prayer': null,
          'remind_offset_min': 0,
          'remind_date': l == null ? null : todayIsoOf(l),
          'remind_before_min': sanitizeBefore(before),
          'group_name': group,
        };
      case TaskMomentKind.date:
        return {
          'remind_at': null,
          'remind_prayer': null,
          'remind_offset_min': 0,
          'remind_date': dateIso,
          'remind_before_min': sanitizeBefore(before),
          'group_name': group,
        };
    }
  }

  /// The draft that describes the moment already stored on [i].
  static TaskDraft fromIdea(Idea i) {
    final kind = momentKindOf(i);
    final base = TaskDraft(before: sanitizeBefore(i.remindBeforeMin), group: i.groupName);
    if (kind == kMomentAt) {
      final l = i.remindAt!.toLocal();
      return base.copyWith(kind: TaskMomentKind.at, at: l);
    }
    if (kind == kMomentPrayer) {
      return base.copyWith(kind: TaskMomentKind.prayer, prayer: i.remindPrayer, offsetMin: i.remindOffsetMin, dateIso: i.remindDate);
    }
    if (kind == kMomentDate) {
      return base.copyWith(kind: TaskMomentKind.date, dateIso: i.remindDate);
    }
    return base;
  }
}

/// Adds or removes one lead time; at most [kBeforeCount] are kept (a sixth is ignored).
List<int> toggleBefore(List<int> current, int minutes) {
  if (current.contains(minutes)) return [for (final c in current) if (c != minutes) c];
  if (current.length >= kBeforeCount) return current;
  return [...current, minutes]..sort();
}

/// One title per non-empty line (white space collapsed), at most [kBatchMaxTasks].
List<String> parseBatchLines(String raw) {
  final out = <String>[];
  for (final line in raw.split(RegExp(r'\r?\n'))) {
    final t = line.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.isEmpty) continue;
    out.add(t);
    if (out.length >= kBatchMaxTasks) break;
  }
  return out;
}

/// N open tasks, one per line, all with the same group and the same moment of [draft].
List<Idea> newTasksBatch(String raw, TaskDraft draft) {
  final patch = draft.toPatch();
  return [
    for (final title in parseBatchLines(raw))
      Idea.create(title: title, kind: IdeaKind.task, status: IdeaStatus.active).copyWithJson(patch),
  ];
}
