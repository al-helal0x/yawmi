// OWNER: Member 5. Goals in pages on the dashboard: pages of the week next to the minutes; minutes goals keep their numbers.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/stats/stats_compute.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final DateTime _t = DateTime.utc(2026);
final DateTime _ws = DateTime(2026, 11, 14);
final DateTime _today = DateTime(2026, 11, 17); // 4th day of the week

Goal _goal(String id, {String unit = 'minutes', int min = 0, int pages = 0}) => Goal(
    id: id, userId: '', createdAt: _t, updatedAt: _t, title: 'هدف $id', weeklyTargetMin: min, weeklyTargetPages: pages, unit: unit,
    active: true, domain: GoalDomain.reading);

Activity _act(String id, String goalId, DateTime at, int min, {int? pages}) => Activity(
    id: id, userId: '', createdAt: _t, updatedAt: _t, goalId: goalId, title: 'x', domain: GoalDomain.reading,
    startedAt: at.toUtc(), durationMin: min, status: ActivityStatus.done, pages: pages);

void main() {
  test('هدف دقائق: الأرقام القديمة نفسها ولا صفحات', () {
    final bars = goalBars([_goal('a', min: 140)], [_act('1', 'a', DateTime(2026, 11, 15, 9), 60, pages: 20)], _ws, _today);
    final b = bars.single;
    expect([b.doneMin, b.target, b.expectedMin, b.fraction, b.pct], [60, 140, 80, 60 / 140, 43]);
    expect([b.hasPages, b.targetPages, b.donePages], [false, 0, 0]);
  });

  test('هدف صفحات: يظهر بصفحاته الأسبوعية دون هدف دقائق', () {
    final acts = [_act('1', 'b', DateTime(2026, 11, 15, 9), 30, pages: 20), _act('2', 'b', DateTime(2026, 11, 16, 9), 30, pages: 15)];
    final b = goalBars([_goal('b', unit: 'pages', pages: 140)], acts, _ws, _today).single;
    expect([b.target, b.targetPages, b.donePages, b.hasPages], [0, 140, 35, true]);
    expect(b.fraction, 35 / 140);
    expect(b.expectedPages, 80); // 140 * 4 / 7 = 80 exactly
    expect(b.expectedFraction, 80 / 140);
    expect(b.pct, 25);
  });

  test('الاثنان: الدقائق والصفحات معاً', () {
    final b = goalBars([_goal('c', unit: 'both', min: 100, pages: 70)], [_act('1', 'c', DateTime(2026, 11, 15, 9), 50, pages: 14)], _ws, _today).single;
    expect([b.doneMin, b.target, b.donePages, b.targetPages], [50, 100, 14, 70]);
    expect(b.fraction, 0.5); // the minutes fraction
  });

  test('تقريب الصفحات المتوقعة بالأعداد الصحيحة نصفاً لأعلى', () {
    // 10 pages, 3 of 7 days: 30 / 7 = 4.28 -> 4;  10 pages, 4 days: 40 / 7 = 5.71 -> 6; 7 pages, ... exact .5 needs n even: use 3.5 -> 4
    final g = _goal('d', unit: 'pages', pages: 10);
    expect(goalBars([g], const [], _ws, DateTime(2026, 11, 16)).single.expectedPages, 4);
    expect(goalBars([g], const [], _ws, DateTime(2026, 11, 17)).single.expectedPages, 6);
    final h = _goal('h', unit: 'pages', pages: 7);
    expect(goalBars([h], const [], _ws, DateTime(2026, 11, 14)).single.expectedPages, 1); // 7 * 1 / 7
  });

  test('هدف بلا أي هدف لا يظهر، وترتيب الأهداف القديمة لم يتغير', () {
    final goals = [_goal('x'), _goal('a', min: 100), _goal('b', min: 100)];
    final acts = [_act('1', 'a', DateTime(2026, 11, 15), 80), _act('2', 'b', DateTime(2026, 11, 15), 20)];
    final bars = goalBars(goals, acts, _ws, _today);
    expect([for (final b in bars) b.goal.id], ['b', 'a']); // the one most behind first
  });

  test('مؤشر إنجاز الأهداف لا يتأثر بأهداف الصفحات فقط', () {
    final pct = goalsAchievementPct([_goal('a', min: 100), _goal('b', unit: 'pages', pages: 50)], [_act('1', 'a', DateTime(2026, 11, 15), 50)], _ws);
    expect(pct, 50);
  });
}
