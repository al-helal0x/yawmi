// OWNER: Member 5. «ماذا أفعل؟» (contracts/today_v2.md §5, §6). Pure Dart: no clock, no database.
import '../../shared/engine_types.dart';
import '../../shared/models/models.dart';
import 'today_strings.dart';

enum OptionKind { task, quran, goal, rest }

class Option {
  const Option({required this.kind, this.id, required this.title});
  final OptionKind kind;

  /// The task id or the goal id; null for the ward and for rest.
  final String? id;
  final String title;
}

const int _kMaxTodayTasks = 3;
const int _kMaxTomorrowTasks = 3;
const int _kMaxGoals = 2;

/// In order: today's tasks, tomorrow's tasks, the ward, gap suggestions, rest.
/// [today] and [tomorrow] come ordered from `dayTasks`; [gapSuggestions] from `suggestForGap` for [minutes].
/// [quranRemaining] counts the items of today's ward with no record yet.
/// Tasks have no duration, so nothing here is filtered by [minutes].
List<Option> freeOptions({
  required int minutes,
  required List<Idea> today,
  required List<Idea> tomorrow,
  required int quranRemaining,
  required List<Suggestion> gapSuggestions,
}) {
  return [
    for (final t in today.take(_kMaxTodayTasks)) Option(kind: OptionKind.task, id: t.id, title: t.title),
    for (final t in tomorrow.take(_kMaxTomorrowTasks)) Option(kind: OptionKind.task, id: t.id, title: t.title),
    if (quranRemaining > 0) const Option(kind: OptionKind.quran, title: TodayStrings.quranWard),
    for (final s in gapSuggestions.take(_kMaxGoals)) Option(kind: OptionKind.goal, id: s.goalId, title: s.title),
    const Option(kind: OptionKind.rest, title: TodayStrings.rest),
  ];
}
