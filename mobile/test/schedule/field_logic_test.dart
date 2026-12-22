// OWNER: Member 4. Field mode rules against field_questions.json, field_answers.json and tasks_for_moment.json:
// EVERY case of the three vectors, plus edges of my own.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/field/field_logic.dart';

Map<String, dynamic> _vector(String name) => jsonDecode(File('../contracts/test_vectors/$name').readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> _list(Object? o) => [for (final x in o as List) Map<String, dynamic>.from(x as Map)];

void main() {
  group('field_questions.json: pendingQuestions', () {
    final doc = _vector('field_questions.json');
    final cases = _list(doc['cases']);
    test('the constants are the contract ones', () {
      final c = doc['constants'] as Map;
      expect(kBlockAskWindowMin, c['block_ask_window_min']);
      expect(kPrayerAskAfterEndMin, c['prayer_ask_after_end_min']);
      expect(kWakeAskWindowMin, c['wake_ask_window_min']);
      expect(kMissedLimit, c['missed_limit']);
    });
    for (final c in cases) {
      test(c['name'] as String, () {
        final got = pendingQuestions(
          fieldMode: c['field_mode'] as bool,
          skipped: {for (final s in c['skipped'] as List) s as String},
          nowMin: c['now_min'] as int,
          items: [for (final i in _list(c['items'])) FieldItem.fromJson(i)],
        );
        expect(got.toJson(), {'now': c['now'], 'missed': c['missed']});
      });
    }
  });

  group('field_answers.json: blockAnswer', () {
    for (final c in _list(_vector('field_answers.json')['block_answer'])) {
      test(c['name'] as String, () {
        final kind = BlockAnswerKind.values.firstWhere((k) => k.name == c['answer']);
        final choice = EndChoice.values.firstWhere((k) => k.wire == c['end_choice']);
        final got = blockAnswer(
          answer: kind,
          plannedStart: c['planned_start'] as int,
          plannedEnd: c['planned_end'] as int,
          now: c['now'] as int,
          endChoice: choice,
          atEnd: c['at_end'] as int?,
          atStart: c['at_start'] as int?,
        );
        expect(got.toJson(), {'event': c['event'], 'activity': c['activity']});
      });
    }
  });

  group('field_answers.json: splitPrayer', () {
    var n = 0;
    for (final c in _list(_vector('field_answers.json')['split_prayer'])) {
      test('case ${n++}: ${c['depart']}..${c['done']}', () {
        final got = splitPrayer(depart: c['depart'] as int, done: c['done'] as int, walk: c['walk_min'] as int, prayer: c['prayer_min'] as int, ret: c['return_min'] as int);
        expect(got?.toJson(), c['split']);
      });
    }
  });

  group('tasks_for_moment.json: tasksForMoment', () {
    final doc = _vector('tasks_for_moment.json');
    test('the limit is the contract one', () => expect(kMomentTasksLimit, (doc['constants'] as Map)['limit']));
    for (final c in _list(doc['cases'])) {
      test(c['name'] as String, () {
        final got = tasksForMoment(
          nowMin: c['now_min'] as int,
          prayerEnd: {for (final e in (c['prayer_end'] as Map).entries) e.key as String: e.value as int},
          tasks: [for (final t in _list(c['tasks'])) MomentTask.fromJson(t)],
        );
        expect(got.toJson(), {'ids': c['ids'], 'more': c['more']});
      });
    }
  });

  group('edges', () {
    test('field mode off: nothing even with open questions', () {
      final r = pendingQuestions(fieldMode: false, skipped: const {}, nowMin: 800, items: const [FieldItem.wake(ref: 'w', wakeMin: 300, state: kStateOpen)]);
      expect(r.now, isEmpty);
      expect(r.missed, isEmpty);
    });

    test('a skipped ref is never asked again and never listed as missed', () {
      const items = [FieldItem.block(ref: 'a', blockKind: 'work', endMin: 100, state: kStateOpen)];
      expect(pendingQuestions(fieldMode: true, skipped: const {'a'}, nowMin: 200, items: items).now, isEmpty);
      expect(pendingQuestions(fieldMode: true, skipped: const {'a'}, nowMin: 900, items: items).missed, isEmpty);
    });

    test('commute / margin / sleep / prayer blocks are never asked', () {
      for (final k in ['commute', 'margin', 'free', 'prayer', 'sleep']) {
        final r = pendingQuestions(fieldMode: true, skipped: const {}, nowMin: 200, items: [FieldItem.block(ref: 'a', blockKind: k, endMin: 100, state: kStateOpen)]);
        expect(r.now, isEmpty, reason: k);
      }
    });

    test('the card shows ONE question first: prayer_done, prayer_depart, wake, block', () {
      const items = [
        FieldItem.block(ref: 'b', blockKind: 'work', endMin: 590, state: kStateOpen),
        FieldItem.wake(ref: 'w', wakeMin: 400, state: kStateOpen),
        FieldItem.prayer(ref: 'p1', startMin: 595, endMin: 630, state: kStateNone),
        FieldItem.prayer(ref: 'p2', startMin: 580, endMin: 620, state: kStateDeparted),
      ];
      final r = pendingQuestions(fieldMode: true, skipped: const {}, nowMin: 600, items: items);
      expect([for (final q in r.now) q.type], [kQuestionPrayerDone, kQuestionPrayerDepart, kQuestionWake, kQuestionBlock]);
    });

    test('the prayer window ends 120 minutes after the block ends; an answered prayer is never asked', () {
      const open = FieldItem.prayer(ref: 'p', startMin: 100, endMin: 140, state: kStateNone);
      expect(pendingQuestions(fieldMode: true, skipped: const {}, nowMin: 99, items: const [open]).now, isEmpty);
      expect(pendingQuestions(fieldMode: true, skipped: const {}, nowMin: 100, items: const [open]).now.length, 1);
      expect(pendingQuestions(fieldMode: true, skipped: const {}, nowMin: 259, items: const [open]).now.length, 1);
      expect(pendingQuestions(fieldMode: true, skipped: const {}, nowMin: 260, items: const [open]).now, isEmpty);
      const done = FieldItem.prayer(ref: 'p', startMin: 100, endMin: 140, state: kStateAnswered);
      expect(pendingQuestions(fieldMode: true, skipped: const {}, nowMin: 120, items: const [done]).now, isEmpty);
    });

    test('yesterday (negative minutes) block goes to missed, newest first, at most 5', () {
      final items = [for (var i = 0; i < 8; i++) FieldItem.block(ref: 'y$i', blockKind: 'course', endMin: -600 + i, state: kStateOpen)];
      final r = pendingQuestions(fieldMode: true, skipped: const {}, nowMin: 100, items: items);
      expect([for (final q in r.missed) q.ref], ['y7', 'y6', 'y5', 'y4', 'y3']);
    });

    test('splitPrayer never gives a negative part and always adds up', () {
      for (var t = 1; t < 120; t++) {
        for (final w in [[8, 10, 8], [0, 10, 0], [5, 12, 8], [1, 1, 1], [0, 0, 3]]) {
          final s = splitPrayer(depart: 0, done: t, walk: w[0], prayer: w[1], ret: w[2])!;
          expect(s.walkMin >= 0 && s.prayerMin >= 0 && s.returnMin >= 0, true, reason: '$t $w');
          expect(s.walkMin + s.prayerMin + s.returnMin, t, reason: '$t $w');
        }
      }
    });

    test('a task tied to a prayer shows only after that prayer block ended', () {
      const t = [MomentTask(id: 'a', prayer: 'dhuhr')];
      expect(tasksForMoment(nowMin: 789, prayerEnd: const {'dhuhr': 790}, tasks: t).ids, isEmpty);
      expect(tasksForMoment(nowMin: 790, prayerEnd: const {'dhuhr': 790}, tasks: t).ids, ['a']);
    });

    test('the inline time stepper stays inside its range', () {
      expect(stepMinute(600, 5, 540, 610), 605);
      expect(stepMinute(608, 5, 540, 610), 610);
      expect(stepMinute(541, -10, 540, 610), 540);
      expect(stepMinute(600, 5, 700, 650), 700); // an empty range: the lower end
      expect(minuteLabel(-30), '23:30');
      expect(minuteLabel(1470), '00:30');
      expect(minuteLabel(75), '01:15');
    });
  });
}
