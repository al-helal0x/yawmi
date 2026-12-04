// OWNER: Member 5. Dashboard maths + insight rules (dashboard_spec.md).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/sleep/sleep_adherence.dart';
import 'package:yawmi/features/stats/stats_compute.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final ws = DateTime(2026, 11, 14); // Saturday
final t = DateTime.utc(2026);

UserSettings settings({String? bed, String? wake}) => UserSettings(
    id: 's', userId: '', createdAt: t, updatedAt: t, targetBedtime: bed, targetWakeTime: wake);
Goal goal(String id, int target, {bool active = true, GoalDomain d = GoalDomain.other}) =>
    Goal(id: id, userId: '', createdAt: t, updatedAt: t, title: 'هدف $id', weeklyTargetMin: target, active: active, domain: d);
Activity act(String? gid, int min, DateTime at, {ActivityStatus s = ActivityStatus.done, GoalDomain d = GoalDomain.other}) => Activity(
    id: '$gid$min${at.microsecondsSinceEpoch}', userId: '', createdAt: t, updatedAt: t,
    goalId: gid, title: 'x', domain: d, startedAt: at.toUtc(), durationMin: min, status: s);
Trip trip(int min, DateTime at) => Trip(id: '$min${at.day}', userId: '', createdAt: t, updatedAt: t, startedAt: at.toUtc(), durationMin: min);
Idea idea(int i, {IdeaStatus s = IdeaStatus.inbox}) => Idea(id: 'i$i', userId: '', createdAt: t, updatedAt: t, title: 't$i', status: s);
SleepLog sleep(String a, String b) => SleepLog(
    id: a, userId: '', createdAt: t, updatedAt: t, sleepStart: DateTime.parse(a), sleepEnd: DateTime.parse(b));
ResolvedBlock block(BlockKind k, DateTime s, DateTime e) => ResolvedBlock(title: 'b', kind: k, start: s, end: e);
Gap gap(DateTime s, DateTime e) => Gap(start: s, end: e, minutes: e.difference(s).inMinutes, usableMinutes: 0);

void main() {
  group('pctChange', () {
    test('بلا خط أساس → null', () => expect(pctChange(50, 0), isNull));
    test('زيادة ونقصان', () {
      expect(pctChange(120, 100), 20);
      expect(pctChange(50, 100), -50);
    });
  });

  group('timeByKind', () {
    final day = DateTime(2026, 11, 14);
    test('يقصّ الكتل على حدود اليوم ويجمع الفراغات', () {
      final d = DayEngine(
        date: day,
        dayStart: DateTime(2026, 11, 14, 5),
        dayEnd: DateTime(2026, 11, 14, 23),
        blocks: [
          block(BlockKind.university, DateTime(2026, 11, 14, 8), DateTime(2026, 11, 14, 12)),
          block(BlockKind.sleep, DateTime(2026, 11, 14, 22), DateTime(2026, 11, 15, 6)), // clipped at 23:00
        ],
        gaps: [gap(DateTime(2026, 11, 14, 12), DateTime(2026, 11, 14, 14))],
      );
      final r = timeByKind([d]);
      expect(r[BlockKind.university], 240);
      expect(r[BlockKind.sleep], 60);
      expect(r[BlockKind.free], 120);
      expect(r[BlockKind.work], 0);
    });
    test('التداخل يُحتسب مرة واحدة', () {
      final d = DayEngine(
        date: day,
        dayStart: DateTime(2026, 11, 14, 5),
        dayEnd: DateTime(2026, 11, 14, 23),
        blocks: [
          block(BlockKind.course, DateTime(2026, 11, 14, 9), DateTime(2026, 11, 14, 11)),
          block(BlockKind.commute, DateTime(2026, 11, 14, 10), DateTime(2026, 11, 14, 12)),
        ],
        gaps: const [],
      );
      final r = timeByKind([d]);
      expect(r[BlockKind.course], 120);
      expect(r[BlockKind.commute], 60);
    });
  });

  group('activities', () {
    final acts = [
      act('a', 30, DateTime(2026, 11, 14, 9)),
      act('a', 20, DateTime(2026, 11, 15, 9), d: GoalDomain.quran),
      act('a', 99, DateTime(2026, 11, 21, 9)), // next week
      act('a', 50, DateTime(2026, 11, 16), s: ActivityStatus.planned),
    ];
    test('وقت مستثمر: المنجز داخل الأسبوع فقط', () => expect(investedMinutes(acts, ws), 50));
    test('أعمدة الإنجاز اليومي 7 أيام بحسب المجال', () {
      final d = dailyAchievement(acts, ws);
      expect(d.length, 7);
      expect(d[0].total, 30);
      expect(d[1].byDomain[GoalDomain.quran], 20);
      expect(d[2].total, 0);
    });
  });

  group('goals', () {
    test('elapsedDays: أسبوع حالي/سابق/قادم', () {
      expect(elapsedDays(ws, DateTime(2026, 11, 14)), 1);
      expect(elapsedDays(ws, DateTime(2026, 11, 18)), 5);
      expect(elapsedDays(ws, DateTime(2026, 12, 30)), 7);
      expect(elapsedDays(ws, DateTime(2026, 11, 10)), 0);
    });
    test('الأشرطة مرتبة بالأكثر تأخراً مع المتوقع إلى اليوم', () {
      final bars = goalBars(
        [goal('x', 70), goal('y', 70), goal('off', 70, active: false), goal('z', 0)],
        [act('x', 70, DateTime(2026, 11, 15)), act('y', 7, DateTime(2026, 11, 15))],
        ws,
        DateTime(2026, 11, 16), // 3 days elapsed
      );
      expect(bars.map((b) => b.goal.id).toList(), ['y', 'x']);
      expect(bars.first.expectedMin, 30);
      expect(bars.first.pct, 10);
      expect(bars.last.fraction, 1.0);
    });
    test('إنجاز الأهداف %= Σ المنجز / Σ الهدف (حرفياً)', () {
      expect(goalsAchievementPct([goal('x', 100), goal('y', 100)], [act('x', 100, DateTime(2026, 11, 15))], ws), 50);
      expect(goalsAchievementPct([goal('z', 0)], [], ws), isNull);
    });
  });

  group('insights', () {
    InsightInput input({
      Adherence? window,
      bool hasBed = true,
      List<GoalBar> goals = const [],
      int elapsed = 3,
      List<DailyBar> daily = const [],
      int free = 0,
      int invested = 0,
      int inbox = 0,
      int commute = 0,
      int prevCommute = 0,
    }) =>
        InsightInput(
          hasBedtimeTarget: hasBed,
          window: window ?? const Adherence(nights: [], trackedNights: 0),
          goals: goals,
          elapsedDays: elapsed,
          daily: daily,
          freeMin: free,
          investedMin: invested,
          inboxIdeas: inbox,
          commuteMin: commute,
          prevCommuteMin: prevCommute,
        );

    Adherence lateWindow() => sleepAdherence(settings(bed: '23:00'), [
          sleep('2026-11-09T23:50', '2026-11-10T06:00'), // +50
          sleep('2026-11-10T23:40', '2026-11-11T06:00'), // +40
          sleep('2026-11-11T23:00', '2026-11-12T06:00'), // met
          sleep('2026-11-12T23:30', '2026-11-13T06:00'), // +30 met (== tolerance)
        ]);

    test('بلا بيانات → لا رؤى', () => expect(buildInsights(input()), isEmpty));

    test('1: التأخر عن النوم بالنص الحرفي', () {
      final w = lateWindow();
      expect(w.trackedNights, 4);
      expect(w.bedtimeRatePct, 50);
      final r = buildInsights(input(window: w));
      expect(r.first.kind, InsightKind.sleepLate);
      expect(r.first.text, 'تأخرتَ عن موعد نومك في 2 من 4 ليالٍ، بمتوسط 45 دقيقة.');
    });

    test('1: لا تظهر بأقل من 3 ليالٍ أو نسبة ≥ 60%', () {
      final two = sleepAdherence(settings(bed: '23:00'), [
        sleep('2026-11-09T23:50', '2026-11-10T06:00'),
        sleep('2026-11-10T23:50', '2026-11-11T06:00'),
      ]);
      expect(buildInsights(input(window: two)).where((i) => i.kind == InsightKind.sleepLate), isEmpty);
    });

    test('2: سلسلة 3 ليالٍ فأكثر', () {
      final w = sleepAdherence(settings(bed: '23:00'), [
        sleep('2026-11-09T23:00', '2026-11-10T06:00'),
        sleep('2026-11-10T23:00', '2026-11-11T06:00'),
        sleep('2026-11-11T23:10', '2026-11-12T06:00'),
      ]);
      final r = buildInsights(input(window: w));
      expect(r.first.text, 'التزمتَ بموعد نومك 3 ليالٍ متتالية. استمر!');
    });

    test('3: هدف متأخر بعد 5 أيام وأقل من 40%', () {
      final bars = goalBars([goal('x', 100)], [act('x', 39, DateTime(2026, 11, 15))], ws, DateTime(2026, 11, 18));
      final r = buildInsights(input(goals: bars, elapsed: 5));
      expect(r.single.text, 'هدف «هدف x» متأخر: أنجزتَ 39% والأسبوع يوشك على الانتهاء.');
      // 4 days elapsed: not yet
      expect(buildInsights(input(goals: bars, elapsed: 4)), isEmpty);
      // 40% exactly: not behind
      final ok = goalBars([goal('x', 100)], [act('x', 40, DateTime(2026, 11, 15))], ws, DateTime(2026, 11, 18));
      expect(buildInsights(input(goals: ok, elapsed: 6)), isEmpty);
    });

    test('4: أفضل الأيام إنجازاً', () {
      final daily = dailyAchievement([act('a', 30, DateTime(2026, 11, 14, 9)), act('a', 80, DateTime(2026, 11, 16, 9))], ws);
      final r = buildInsights(input(daily: daily));
      expect(r.single.text, 'أفضل أيامك إنجازاً هو الإثنين (80 دقيقة).');
    });

    test('5: فراغ غير مستثمر ≥ 300 دقيقة', () {
      final r = buildInsights(input(free: 700, invested: 100));
      expect(r.single.text, 'لديك حوالي 10 ساعات فراغ لم تُسجّل لها نشاطاً هذا الأسبوع.');
      expect(buildInsights(input(free: 399, invested: 100)), isEmpty);
    });

    test('6: وارد ≥ 10', () {
      expect(buildInsights(input(inbox: 10)).single.text, 'لديك 10 فكرة في الوارد؛ خصص 10 دقائق لفرزها.');
      expect(buildInsights(input(inbox: 9)), isEmpty);
    });

    test('7: ارتفاع المواصلات ≥ 20%', () {
      expect(buildInsights(input(commute: 150, prevCommute: 100)).single.text, 'زادت مواصلاتك 50% عن الأسبوع الماضي.');
      expect(buildInsights(input(commute: 110, prevCommute: 100)), isEmpty);
      expect(buildInsights(input(commute: 110, prevCommute: 0)), isEmpty);
    });

    test('الأولوية: أعلى 4 فقط وبترتيب القواعد', () {
      final w = lateWindow();
      final bars = goalBars([goal('x', 100)], [act('x', 10, DateTime(2026, 11, 15))], ws, DateTime(2026, 11, 19));
      final daily = dailyAchievement([act('x', 10, DateTime(2026, 11, 15))], ws);
      final r = buildInsights(input(window: w, goals: bars, elapsed: 6, daily: daily, free: 900, invested: 10, inbox: 12, commute: 200, prevCommute: 100));
      expect(r.length, 4);
      expect(r.map((e) => e.priority).toList(), [1, 3, 4, 5]);
    });
  });

  group('buildStats (تكامل الحسابات)', () {
    test('بيانات فارغة → hasAnyData=false وKPI فارغة', () {
      final s = buildStats(
        settings: settings(), goals: const [], activities: const [], sleepLogs: const [], trips: const [], ideas: const [],
        days: const [], weekStart: ws, today: DateTime(2026, 11, 16),
      );
      expect(s.hasAnyData, isFalse);
      expect(s.sleepKpi.value, isNull);
      expect(s.goalsKpi.value, isNull);
      expect(s.investedKpi.value, 0);
      expect(s.insights, isEmpty);
    });

    test('مقارنة الأسبوع السابق والتزام النوم الأسبوعي', () {
      final s = buildStats(
        settings: settings(bed: '23:00'),
        goals: [goal('x', 100)],
        activities: [act('x', 60, DateTime(2026, 11, 15)), act('x', 30, DateTime(2026, 11, 8))],
        sleepLogs: [
          sleep('2026-11-14T23:00', '2026-11-15T06:00'), // this week, met
          sleep('2026-11-15T23:50', '2026-11-16T06:00'), // this week, +50
          sleep('2026-11-07T23:00', '2026-11-08T06:00'), // previous week, met
        ],
        trips: [trip(30, DateTime(2026, 11, 15, 8)), trip(20, DateTime(2026, 11, 9, 8))],
        ideas: [idea(1), idea(2, s: IdeaStatus.done)],
        days: const [],
        weekStart: ws,
        today: DateTime(2026, 11, 17),
      );
      expect(s.investedKpi.value, 60);
      expect(s.investedKpi.changePct, 100);
      expect(s.sleepKpi.value, 50);
      expect(s.sleepKpi.changePct, -50); // 50% now vs 100% before = -50 percentage POINTS
      expect(s.sleepKpi.inPoints, isTrue);
      expect(s.goalsKpi.value, 60);
      expect(s.goalsKpi.changePct, 30); // 60% vs 30% = +30 points
      expect(s.goalsKpi.inPoints, isTrue);
      expect(s.investedKpi.inPoints, isFalse);
      expect(s.commuteKpi.value, 30);
      expect(s.commuteKpi.changePct, 50);
      expect(s.hasAnyData, isTrue);
    });
  });

  group('التوصية: النقاط المئوية، الأسبوع المعروض، مصدر المواصلات', () {
    test('pointsChange: فرق نقاط لا نسبة، وnull بلا بيانات في أحد الطرفين', () {
      expect(pointsChange(40, 80), -40);
      expect(pointsChange(60, 30), 30);
      expect(pointsChange(null, 30), isNull);
      expect(pointsChange(60, null), isNull);
    });

    test('نسبة 20% بعد 10%: +10 نقاط (وليس +100%)', () {
      final s = buildStats(
        settings: settings(),
        goals: [goal('x', 100)],
        activities: [act('x', 20, DateTime(2026, 11, 15)), act('x', 10, DateTime(2026, 11, 8))],
        sleepLogs: const [], trips: const [], ideas: const [], days: const [],
        weekStart: ws, today: DateTime(2026, 11, 17),
      );
      expect(s.goalsKpi.changePct, 10);
    });

    SleepLog night(String a, String b) => sleep(a, b);

    test('رؤية التأخر تُحسب على الأسبوع المعروض فقط', () {
      // 3 late nights in the PREVIOUS week + only 1 night in the displayed week
      final logs = [
        night('2026-11-08T23:50', '2026-11-09T06:00'),
        night('2026-11-09T23:50', '2026-11-10T06:00'),
        night('2026-11-10T23:50', '2026-11-11T06:00'),
        night('2026-11-15T23:50', '2026-11-16T06:00'),
      ];
      final s = buildStats(
        settings: settings(bed: '23:00'), goals: const [], activities: const [], sleepLogs: logs,
        trips: const [], ideas: const [], days: const [], weekStart: ws, today: DateTime(2026, 11, 17),
      );
      expect(s.insights.where((i) => i.kind == InsightKind.sleepLate), isEmpty); // 1 tracked night < 3
      expect(s.sleepWindow.trackedNights, 4); // the chart still spans 14 nights
    });

    test('رؤية التأخر والسلسلة تظهران عند توفر ≥ 3 ليالٍ في الأسبوع المعروض', () {
      final late = buildStats(
        settings: settings(bed: '23:00'), goals: const [], activities: const [],
        sleepLogs: [
          night('2026-11-14T23:50', '2026-11-15T06:00'),
          night('2026-11-15T23:50', '2026-11-16T06:00'),
          night('2026-11-16T23:00', '2026-11-17T06:00'),
        ],
        trips: const [], ideas: const [], days: const [], weekStart: ws, today: DateTime(2026, 11, 18),
      );
      expect(late.insights.first.text, 'تأخرتَ عن موعد نومك في 2 من 3 ليالٍ، بمتوسط 50 دقيقة.');
      final streak = buildStats(
        settings: settings(bed: '23:00'), goals: const [], activities: const [],
        sleepLogs: [
          night('2026-11-14T23:00', '2026-11-15T06:00'),
          night('2026-11-15T23:05', '2026-11-16T06:00'),
          night('2026-11-16T22:55', '2026-11-17T06:00'),
        ],
        trips: const [], ideas: const [], days: const [], weekStart: ws, today: DateTime(2026, 11, 18),
      );
      expect(streak.insights.first.text, 'التزمتَ بموعد نومك 3 ليالٍ متتالية. استمر!');
    });

    DayEngine commuteDay(DateTime day, int minutes) => DayEngine(
          date: day,
          dayStart: DateTime(day.year, day.month, day.day, 5),
          dayEnd: DateTime(day.year, day.month, day.day, 23),
          blocks: [block(BlockKind.commute, DateTime(day.year, day.month, day.day, 7), DateTime(day.year, day.month, day.day, 7).add(Duration(minutes: minutes)))],
          gaps: const [],
        );

    test('المواصلات من trips عند وجودها (ولا تُجمع مع كتل الجدول)', () {
      final s = buildStats(
        settings: settings(), goals: const [], activities: const [], sleepLogs: const [],
        trips: [trip(40, DateTime(2026, 11, 15, 8))], ideas: const [],
        days: [commuteDay(DateTime(2026, 11, 14), 90)],
        weekStart: ws, today: DateTime(2026, 11, 17),
      );
      expect(s.commuteKpi.value, 40);
    });

    test('بلا trips في الأسبوع المعروض: من كتل commute، والمقارنة بالأسبوع السابق من المصدر نفسه', () {
      final s = buildStats(
        settings: settings(), goals: const [], activities: const [], sleepLogs: const [],
        trips: [trip(500, DateTime(2026, 11, 9, 8))], // a trip LAST week must not mix in
        ideas: const [],
        days: [commuteDay(DateTime(2026, 11, 14), 60), commuteDay(DateTime(2026, 11, 15), 60)],
        prevDays: [commuteDay(DateTime(2026, 11, 7), 50), commuteDay(DateTime(2026, 11, 8), 50)],
        weekStart: ws, today: DateTime(2026, 11, 17),
      );
      expect(s.commuteKpi.value, 120);
      expect(s.commuteKpi.changePct, 20); // 120 vs 100
      expect(s.insights.any((i) => i.kind == InsightKind.commute), isTrue);
    });
  });
}
