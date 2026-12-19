// OWNER: Member 5. habit_count against contracts/test_vectors/habit_counts.json (every case), and the habit rule inside suggestForGap.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/goals/habit.dart';
import 'package:yawmi/features/goals/habit_strings.dart';
import 'package:yawmi/features/goals/suggest_for_gap.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final DateTime _t = DateTime.utc(2026);

Map<String, dynamic> _vector() {
  for (final p in ['../contracts/test_vectors/habit_counts.json', 'contracts/test_vectors/habit_counts.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('habit_counts.json not found (run flutter test from mobile/)');
}

Goal _goal(String id, int target, {GoalDomain domain = GoalDomain.other}) =>
    Goal(id: id, userId: '', createdAt: _t, updatedAt: _t, title: 'هدف $id', weeklyTargetMin: target, active: true, domain: domain);

Activity _act(String id, String goalId, DateTime at, {int min = 30, ActivityStatus s = ActivityStatus.done, DateTime? deleted}) => Activity(
    id: id, userId: '', createdAt: _t, updatedAt: _t, deletedAt: deleted,
    goalId: goalId, title: 'x', domain: GoalDomain.other, startedAt: at.toUtc(), durationMin: min, status: s);

void main() {
  group('habit_counts.json', () {
    final doc = _vector();
    for (final c in (doc['cases'] as List)) {
      final m = Map<String, dynamic>.from(c as Map);
      test(m['name'] as String, () {
        final items = [
          for (final x in (m['items'] as List))
            HabitItem(
              daysAgo: (x as Map)['days_ago'] as int,
              startMinute: x['start_minute'] as int,
              status: x['status'] as String,
              deleted: x['deleted'] as bool,
            ),
        ];
        expect(habitCount(items, m['now_minute'] as int), m['count']);
      });
    }
  });

  group('habitItemOf: days_ago و start_minute بالتوقيت المحلي', () {
    test('اليوم نفسه ومنذ يومين، والدقيقة من منتصف الليل', () {
      final now = DateTime(2026, 11, 17, 10, 0);
      final a = habitItemOf(_act('1', 'g', DateTime(2026, 11, 17, 8, 30)), now);
      expect([a.daysAgo, a.startMinute, a.status, a.deleted], [0, 510, 'done', false]);
      final b = habitItemOf(_act('2', 'g', DateTime(2026, 11, 15, 23, 59)), now);
      expect([b.daysAgo, b.startMinute], [2, 1439]);
    });

    test('نشاط في الغد: days_ago سالب فلا يُحسب', () {
      final now = DateTime(2026, 11, 17, 10, 0);
      final f = habitItemOf(_act('f', 'g', DateTime(2026, 11, 18, 10, 0)), now);
      expect(f.daysAgo, -1);
      expect(habitCount([f], 600), 0);
    });

    test('غير منجز أو محذوف لا يُحسب', () {
      final now = DateTime(2026, 11, 17, 10, 0);
      final p = habitItemOf(_act('p', 'g', DateTime(2026, 11, 16, 10), s: ActivityStatus.planned), now);
      final d = habitItemOf(_act('d', 'g', DateTime(2026, 11, 16, 10), deleted: DateTime(2026, 11, 16)), now);
      expect(habitCount([p, d], 600), 0);
    });

    test('habitCountOfGoal يعدّ أنشطة الهدف نفسه فقط', () {
      final now = DateTime(2026, 11, 17, 10, 0);
      final acts = [
        _act('1', 'a', DateTime(2026, 11, 16, 10)),
        _act('2', 'a', DateTime(2026, 11, 15, 10, 45)),
        _act('3', 'b', DateTime(2026, 11, 16, 10)),
      ];
      expect(habitCountOfGoal(acts, 'a', now), 2);
      expect(habitCountOfGoal(acts, 'b', now), 1);
      expect(habitCountOfGoal(acts, 'zzz', now), 0);
    });
  });

  group('suggestForGap مع العادة', () {
    final weekStart = DateTime(2026, 11, 14);
    final now = DateTime(2026, 11, 17, 10, 0);
    // A: nothing done (score 1.0). B: 10 of 100 done this week (score 0.9) + habit activities before the week.
    final a = _goal('a', 100);
    final b = _goal('b', 100);
    List<Activity> bHabit(int n) => [
          _act('w', 'b', DateTime(2026, 11, 15, 20), min: 10), // this week, far from 10:00
          for (var i = 0; i < n; i++) _act('h$i', 'b', DateTime(2026, 11, 13 - i, 10, 0)),
        ];

    List<String?> ids(List<Suggestion> s) => [for (final x in s) x.goalId];

    test('بلا now: النتيجة كما كانت بالحرف (الأقل إنجازاً أولاً)', () {
      final r = suggestForGap(gapMin: 45, goals: [a, b], activities: bHabit(4), weekStart: weekStart);
      expect(ids(r), ['a', 'b']);
      expect(r.every((x) => !x.reason.contains(HabitStrings.habitReason)), isTrue);
    });

    test('count = 4: الدرجة 0.9 × 1.4 = 1.26 فيتقدم الهدف ب ويظهر السبب', () {
      final r = suggestForGap(gapMin: 45, goals: [a, b], activities: bHabit(4), weekStart: weekStart, now: now);
      expect(ids(r), ['b', 'a']);
      expect(r.first.reason, HabitStrings.withHabit('متبقي لك 90 دقيقة من هدف «هدف b» هذا الأسبوع'));
      expect(r.last.reason.contains(HabitStrings.habitReason), isFalse);
    });

    test('count = 1: تعديل خفيف (0.99) لا يغيّر الترتيب ولا يضيف السبب', () {
      final r = suggestForGap(gapMin: 45, goals: [a, b], activities: bHabit(1), weekStart: weekStart, now: now);
      expect(ids(r), ['a', 'b']);
      expect(r.every((x) => !x.reason.contains(HabitStrings.habitReason)), isTrue);
    });

    test('count = 2: السبب يُضاف (والترتيب 0.9×1.2 = 1.08 فيتقدم)', () {
      final r = suggestForGap(gapMin: 45, goals: [a, b], activities: bHabit(2), weekStart: weekStart, now: now);
      expect(ids(r), ['b', 'a']);
      expect(r.first.reason.endsWith(HabitStrings.habitReason), isTrue);
    });

    test('السقف 5: سبعة أنشطة تعطي الزيادة القصوى نفسها (50٪) لا 70٪', () {
      // gap 25 (< 30) boosts reading x1.5. c: 80 remaining -> 0.8 * 1.5 (capped) = 1.2.
      // d (reading): 85 remaining -> 0.85 * 1.5 = 1.275. With the cap d (1.275) is first; without it c would be 0.8 * 1.7 = 1.36.
      final c = _goal('c', 100);
      final d = _goal('d', 100, domain: GoalDomain.reading);
      final acts = [
        _act('cw', 'c', DateTime(2026, 11, 15, 20), min: 20),
        _act('dw', 'd', DateTime(2026, 11, 15, 20), min: 15),
        for (var i = 0; i < 7; i++) _act('ch$i', 'c', DateTime(2026, 11, 13 - i, 10, 0)),
      ];
      final r = suggestForGap(gapMin: 25, goals: [c, d], activities: acts, weekStart: weekStart, now: now);
      expect(ids(r), ['d', 'c']);
      expect(r.last.reason.endsWith(HabitStrings.habitReason), isTrue);
    });

    test('عادة بلا فراغ كافٍ: لا اقتراحات كما كان', () {
      expect(suggestForGap(gapMin: 14, goals: [a, b], activities: bHabit(4), weekStart: weekStart, now: now), isEmpty);
    });
  });

  test('نص العادة محايد وثابت', () {
    expect(HabitStrings.habitReason, 'تفعله عادة في مثل هذا الوقت');
  });
}
