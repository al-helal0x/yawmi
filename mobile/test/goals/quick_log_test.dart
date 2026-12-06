// OWNER: Member 5. Quick achievement log payload + today's total (contracts/phase3_routines.md §9).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/goals/goal_progress.dart';
import 'package:yawmi/features/goals/quick_log.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final t = DateTime.utc(2026);
Goal goal({GoalDomain d = GoalDomain.quran, int target = 140}) =>
    Goal(id: 'g1', userId: '', createdAt: t, updatedAt: t, title: 'ورد القرآن', domain: d, weeklyTargetMin: target);

void main() {
  test('الأزرار الجاهزة: 5 و10 و15 و20 و30 بالترتيب', () {
    expect(kQuickLogPresets, [5, 10, 15, 20, 30]);
  });

  group('parseQuickMinutes', () {
    test('أرقام صحيحة ضمن 1..1440', () {
      expect(parseQuickMinutes('25'), 25);
      expect(parseQuickMinutes('  7 '), 7);
      expect(parseQuickMinutes('1'), 1);
      expect(parseQuickMinutes('1440'), 1440);
    });
    test('أرقام عربية-هندية وفارسية', () {
      expect(parseQuickMinutes('٢٥'), 25);
      expect(parseQuickMinutes('۱۰'), 10);
    });
    test('مرفوض: فراغ، صفر، سالب، عشري، نص، أكبر من يوم', () {
      for (final bad in ['', '  ', '0', '-5', '5.5', '١٢س', 'abc', '1441', '99999']) {
        expect(parseQuickMinutes(bad), isNull, reason: '"$bad"');
      }
    });
  });

  group('quickLogActivity (حمولة التسجيل)', () {
    final now = DateTime(2026, 11, 16, 9, 30);

    test('started_at = الآن، status = done، النطاق = نطاق الهدف، duration_min = المختار', () {
      final a = quickLogActivity(goal(), 20, now: now);
      expect(a.startedAt, now.toUtc());
      expect(a.status, ActivityStatus.done);
      expect(a.domain, GoalDomain.quran);
      expect(a.durationMin, 20);
      expect(a.goalId, 'g1');
      expect(a.title, 'ورد القرآن');
      expect(a.deletedAt, isNull);
    });

    test('النطاق يتبع الهدف لا قيمة ثابتة', () {
      expect(quickLogActivity(goal(d: GoalDomain.reading), 5, now: now).domain, GoalDomain.reading);
      expect(quickLogActivity(goal(d: GoalDomain.skill), 5, now: now).domain, GoalDomain.skill);
    });

    test('كل زر جاهز ينتج نشاطاً بمدته', () {
      for (final m in kQuickLogPresets) {
        expect(quickLogActivity(goal(), m, now: now).durationMin, m);
      }
    });

    test('بلا now: يستعمل الوقت الحالي (UTC)', () {
      final before = DateTime.now().toUtc();
      final a = quickLogActivity(goal(), 10);
      final after = DateTime.now().toUtc();
      expect(!a.startedAt.isBefore(before) && !a.startedAt.isAfter(after), isTrue);
    });
  });

  group('التقدم ومجموع اليوم يتحدثان فوراً بعد التسجيل', () {
    final ws = DateTime(2026, 11, 14);
    final now = DateTime(2026, 11, 16, 12);

    test('نشاط سريع جديد يزيد الأسبوع واليوم معاً', () {
      final g = goal();
      var acts = <Activity>[quickLogActivity(g, 30, now: DateTime(2026, 11, 15, 8))]; // yesterday
      var p = computeProgress([g], acts, ws, now: now).single;
      expect(p.doneMin, 30);
      expect(p.todayMin, 0);
      acts = [...acts, quickLogActivity(g, 20, now: now)];
      p = computeProgress([g], acts, ws, now: now).single;
      expect(p.doneMin, 50);
      expect(p.todayMin, 20);
      acts = [...acts, quickLogActivity(g, 5, now: now)];
      p = computeProgress([g], acts, ws, now: now).single;
      expect(p.doneMin, 55);
      expect(p.todayMin, 25);
      expect(p.remaining, 85);
    });

    test('اليوم يحسب المنجز لهذا الهدف فقط ولا يحسب المحذوف أو غير المنجز', () {
      final g = goal();
      final other = Goal(id: 'g2', userId: '', createdAt: t, updatedAt: t, title: 'x', weeklyTargetMin: 10);
      final acts = [
        quickLogActivity(g, 10, now: now),
        quickLogActivity(other, 99, now: now),
        Activity.create(goalId: 'g1', title: 'خطة', startedAt: now.toUtc(), durationMin: 77, status: ActivityStatus.planned),
      ];
      expect(computeProgress([g], acts, ws, now: now).single.todayMin, 10);
    });

    test('بلا now: يبقى الحساب سليماً (اليوم الحالي)', () {
      final g = goal();
      final p = computeProgress([g], [quickLogActivity(g, 15)], DateTime.now().subtract(const Duration(days: 1)));
      expect(p.single.todayMin, 15);
    });
  });
}
