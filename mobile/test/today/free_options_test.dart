// OWNER: Member 5. «ماذا أفعل؟» (contracts/today_v2.md §5).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/today/free_options.dart';
import 'package:yawmi/features/today/today_strings.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

Idea _task(String id) => Idea(
      id: id,
      userId: '',
      createdAt: DateTime.utc(2026, 11),
      updatedAt: DateTime.utc(2026, 11),
      title: 'مهمة $id',
      kind: IdeaKind.task,
      status: IdeaStatus.active,
    );

Suggestion _goal(String id) => Suggestion(goalId: id, title: 'هدف $id', domain: GoalDomain.reading, minutes: 20, reason: '');

List<String> _rows(List<Option> options) => [for (final o in options) '${o.kind.name}:${o.id ?? '-'}'];

List<Option> _options({
  List<String> today = const [],
  List<String> tomorrow = const [],
  int quran = 0,
  List<String> goals = const [],
  int minutes = 30,
}) =>
    freeOptions(
      minutes: minutes,
      today: [for (final id in today) _task(id)],
      tomorrow: [for (final id in tomorrow) _task(id)],
      quranRemaining: quran,
      gapSuggestions: [for (final id in goals) _goal(id)],
    );

void main() {
  test('الترتيب والحدود: 3 لليوم و3 للغد ثم الورد ثم هدفان ثم الراحة', () {
    final r = _options(today: ['a', 'b', 'c', 'd'], tomorrow: ['e', 'f', 'g', 'h'], quran: 5, goals: ['x', 'y', 'z']);
    expect(_rows(r), [
      'task:a',
      'task:b',
      'task:c',
      'task:e',
      'task:f',
      'task:g',
      'quran:-',
      'goal:x',
      'goal:y',
      'rest:-',
    ]);
  });

  test('غياب كل شيء يبقي «سأرتاح»', () {
    final r = _options();
    expect(_rows(r), ['rest:-']);
    expect(r.first.title, TodayStrings.rest);
  });

  test('العناوين من المهمة والهدف والورد', () {
    final r = _options(today: ['a'], quran: 1, goals: ['x']);
    expect([for (final o in r) o.title], ['مهمة a', TodayStrings.quranWard, 'هدف x', TodayStrings.rest]);
  });

  test('لا ورد متبقٍ = لا خيار ورد', () {
    expect(_rows(_options(quran: 0, goals: ['x'])), ['goal:x', 'rest:-']);
  });

  test('المهام لا تُرشَّح بالوقت', () {
    expect(_rows(_options(today: ['a'], minutes: 10)), ['task:a', 'rest:-']);
  });
}
