// OWNER: Member 5. Same cases as the web suggestForGap tests (algorithms.md §3).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/goals/suggest_for_gap.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/phase4.dart' show kMinGapMin;

final weekStart = DateTime(2026, 11, 14); // Saturday

Goal goal(String id, String title, GoalDomain d, int target, {bool active = true}) => Goal(
      id: id, userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
      title: title, domain: d, weeklyTargetMin: target, active: active);

Activity act(String goalId, int min, {DateTime? at, ActivityStatus st = ActivityStatus.done}) => Activity(
      id: 'a-$goalId-$min-${at?.day}', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
      goalId: goalId, title: 'x', startedAt: (at ?? DateTime(2026, 11, 15, 10)).toUtc(), durationMin: min, status: st);

void main() {
  final reading = goal('r', 'القراءة', GoalDomain.reading, 300);
  final quran = goal('q', 'القرآن', GoalDomain.quran, 140);
  final course = goal('c', 'الكورس', GoalDomain.course, 240);

  test('بلا أهداف → قائمة فارغة', () {
    expect(suggestForGap(gapMin: 60, goals: [], activities: [], weekStart: weekStart), isEmpty);
  });

  test('فراغ أقل من 15 دقيقة → لا اقتراح', () {
    expect(suggestForGap(gapMin: 14, goals: [reading], activities: [], weekStart: weekStart), isEmpty);
  });

  test('الحد الأدنى يأتي من الثابت المشترك: kMinGapMin-1 لا اقتراح، وkMinGapMin اقتراح بالنتيجة السابقة نفسها', () {
    expect(kMinGapMin, 15);
    expect(suggestForGap(gapMin: kMinGapMin - 1, goals: [reading], activities: [], weekStart: weekStart), isEmpty);
    final r = suggestForGap(gapMin: kMinGapMin, goals: [reading], activities: [], weekStart: weekStart);
    expect(r.single.goalId, 'r');
    expect(r.single.minutes, 15);
  });

  test('فراغ 20: المدة 20 ويفضَّل القرآن/القراءة', () {
    final s = suggestForGap(gapMin: 20, goals: [course, reading], activities: [], weekStart: weekStart);
    expect(s.first.goalId, 'r');
    expect(s.first.minutes, 20);
  });

  test('فراغ 60: المدة min(remaining, gap) مقرّبة لـ5', () {
    final s = suggestForGap(gapMin: 60, goals: [reading], activities: [], weekStart: weekStart);
    expect(s.single.minutes, 60);
  });

  test('فراغ 120: يفضَّل الكورس/الدراسة وسقف 120', () {
    final big = goal('b', 'مهارة', GoalDomain.skill, 600);
    final s = suggestForGap(gapMin: 200, goals: [reading, big], activities: [], weekStart: weekStart);
    expect(s.first.goalId, 'b');
    expect(s.first.minutes, 120);
  });

  test('هدف مكتمل يُتجاهل', () {
    final s = suggestForGap(gapMin: 60, goals: [quran, reading], activities: [act('q', 140)], weekStart: weekStart);
    expect(s.map((e) => e.goalId), ['r']);
  });

  test('الأنشطة خارج الأسبوع أو غير المنجزة لا تُحتسب', () {
    final s = suggestForGap(gapMin: 60, goals: [quran], weekStart: weekStart, activities: [
      act('q', 140, at: DateTime(2026, 11, 10)),
      act('q', 140, st: ActivityStatus.planned),
    ]);
    expect(s.single.reason.contains('140'), isTrue);
  });

  test('هدف غير نشط أو بلا هدف أسبوعي يُتجاهل', () {
    final s = suggestForGap(gapMin: 60, weekStart: weekStart, activities: [],
        goals: [goal('x', 'خامل', GoalDomain.other, 100, active: false), goal('y', 'صفر', GoalDomain.other, 0)]);
    expect(s, isEmpty);
  });

  test('الأكثر تأخراً أولاً', () {
    final s = suggestForGap(gapMin: 60, goals: [reading, goal('s', 'مهارة', GoalDomain.other, 300)],
        activities: [act('r', 200)], weekStart: weekStart);
    expect(s.first.goalId, 's');
  });

  test('التعادل: الأقدم نشاطاً أولاً', () {
    final a = goal('a', 'أ', GoalDomain.other, 100);
    final b = goal('b', 'ب', GoalDomain.other, 100);
    final s = suggestForGap(gapMin: 60, goals: [a, b], weekStart: weekStart, activities: [
      act('a', 0, at: DateTime(2026, 11, 16)), act('b', 0, at: DateTime(2026, 11, 14, 8)),
    ]);
    expect(s.first.goalId, 'b');
  });

  test('بحد أقصى 3 اقتراحات، والمدة مضاعف لـ5', () {
    final gs = List.generate(5, (i) => goal('g$i', 'هدف$i', GoalDomain.other, 100 + i));
    final s = suggestForGap(gapMin: 60, goals: gs, activities: [], weekStart: weekStart);
    expect(s.length, 3);
    expect(s.every((e) => e.minutes % 5 == 0), isTrue);
  });

  test('تقريب لأقرب 5 كما في الويب: فراغ 18 → 20 (قد يتجاوز الفراغ بدقيقتين)، فراغ 15 → 15', () {
    expect(suggestForGap(gapMin: 18, goals: [reading], activities: [], weekStart: weekStart).single.minutes, 20);
    expect(suggestForGap(gapMin: 15, goals: [reading], activities: [], weekStart: weekStart).single.minutes, 15);
  });

  test('مقيَّد بالمتبقي ومقرَّب لأقرب 5: متبقي 37 → 35', () {
    final g = goal('g1', 'x', GoalDomain.other, 100);
    expect(suggestForGap(gapMin: 60, goals: [g], activities: [act('g1', 63)], weekStart: weekStart).single.minutes, 35);
  });

  test('فراغ 200 يبقى بسقف 120', () {
    final g = goal('g1', 'x', GoalDomain.course, 600);
    expect(suggestForGap(gapMin: 200, goals: [g], activities: [], weekStart: weekStart).single.minutes, 120);
  });

  test('التعادل: لا نشاط = الأقدم، ثم الأقدم نشاطاً (c, b, a)', () {
    final gs = [goal('a', 'أ', GoalDomain.other, 100), goal('b', 'ب', GoalDomain.other, 100), goal('c', 'ج', GoalDomain.other, 100)];
    final s = suggestForGap(gapMin: 60, goals: gs, weekStart: weekStart, activities: [
      act('a', 0, at: DateTime(2026, 11, 20, 10)), act('b', 0, at: DateTime(2026, 11, 15, 10)),
    ]);
    expect(s.map((e) => e.goalId), ['c', 'b', 'a']);
  });

  test('تعادل كامل (بلا أي نشاط): الترتيب بالـ id لثبات النتيجة', () {
    final gs = [goal('b', 'ب', GoalDomain.other, 100), goal('a', 'أ', GoalDomain.other, 100)];
    expect(suggestForGap(gapMin: 60, goals: gs, activities: [], weekStart: weekStart).map((e) => e.goalId), ['a', 'b']);
  });

  test('الهدف other يستخدم عنوانه في السبب', () {
    final g = goal('g1', 'الرياضة', GoalDomain.other, 50);
    expect(suggestForGap(gapMin: 60, goals: [g], activities: [], weekStart: weekStart).single.reason.contains('«الرياضة»'), isTrue);
  });

  test('السبب بالعربية', () {
    final s = suggestForGap(gapMin: 120, goals: [reading], activities: [act('r', 210)], weekStart: weekStart);
    expect(s.single.reason, 'متبقي لك 90 دقيقة من هدف القراءة هذا الأسبوع');
  });
}
