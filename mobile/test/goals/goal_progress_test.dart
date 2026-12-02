// OWNER: Member 5
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/goals/goal_progress.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final ws = DateTime(2026, 11, 14);
Goal g(String id, int t, {bool active = true}) => Goal(
    id: id, userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026), title: id, weeklyTargetMin: t, active: active);
Activity a(String gid, int m, DateTime at, {ActivityStatus s = ActivityStatus.done}) => Activity(
    id: '$gid$m${at.day}', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
    goalId: gid, title: 't', startedAt: at.toUtc(), durationMin: m, status: s);

void main() {
  test('يجمع المنجز هذا الأسبوع فقط', () {
    final p = computeProgress([g('x', 100)], [
      a('x', 30, DateTime(2026, 11, 14, 9)),
      a('x', 20, DateTime(2026, 11, 20, 23)),
      a('x', 99, DateTime(2026, 11, 21)), // next week
      a('x', 99, DateTime(2026, 11, 13)), // previous week
      a('x', 50, DateTime(2026, 11, 15), s: ActivityStatus.postponed),
    ], ws);
    expect(p.single.doneMin, 50);
    expect(p.single.remaining, 50);
    expect(p.single.fraction, 0.5);
    expect(p.single.completed, isFalse);
  });

  test('هدف مكتمل والنسبة لا تتجاوز 1', () {
    final p = computeProgress([g('x', 60)], [a('x', 90, DateTime(2026, 11, 15))], ws).single;
    expect(p.completed, isTrue);
    expect(p.fraction, 1.0);
    expect(p.remaining, 0);
  });

  test('بلا هدف أسبوعي: النسبة صفر وليس مكتملاً', () {
    final p = computeProgress([g('x', 0)], [], ws).single;
    expect(p.fraction, 0.0);
    expect(p.completed, isFalse);
  });

  test('الترتيب: النشط أولاً ثم الأقل إنجازاً', () {
    final r = computeProgress([g('off', 10, active: false), g('b', 100), g('c', 100)], [a('b', 80, DateTime(2026, 11, 15))], ws);
    expect(r.map((e) => e.goal.id).toList(), ['c', 'b', 'off']);
  });
}
