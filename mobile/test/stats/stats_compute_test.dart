// OWNER: Member 5. Dashboard maths + insight rules (dashboard_spec.md).
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/sleep/sleep_adherence.dart';
import 'package:yawmi/features/stats/stats_compute.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/phase4.dart' show kMinGapMin;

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
ResolvedBlock block(BlockKind k, DateTime s, DateTime e, {String? routineId}) => ResolvedBlock(title: 'b', kind: k, start: s, end: e, routineId: routineId);

void main() {
  group('pctChange', () {
    test('بلا خط أساس → null', () => expect(pctChange(50, 0), isNull));
    test('زيادة ونقصان', () {
      expect(pctChange(120, 100), 20);
      expect(pctChange(50, 100), -50);
    });
  });

  // ------------------------------------------------------------------ rule A: the ledger
  group('الميزان (القاعدة A) — monday_full_day.json', () {
    Map<String, dynamic> vector() {
      for (final p in ['../contracts/test_vectors/monday_full_day.json', 'contracts/test_vectors/monday_full_day.json']) {
        final f = File(p);
        if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      }
      throw StateError('monday_full_day.json not found (run flutter test from mobile/)');
    }

    DateTime at(String date, String hm) {
      final d = date.split('-').map(int.parse).toList();
      final h = hm.split(':').map(int.parse).toList();
      return DateTime(d[0], d[1], d[2], h[0], h[1]);
    }

    List<LedgerBlock> blocksOf(Map<String, dynamic> v) {
      final date = v['date'] as String;
      final kindByTitle = {for (final r in (v['routines'] as List)) (r as Map)['title'] as String: BlockKind.values.firstWhere((k) => k.wire == r['kind'])};
      final marginByTitle = {for (final r in (v['routines'] as List)) (r as Map)['title'] as String: r['margin_min'] as int?};
      return [
        for (final b in (v['expected_blocks'] as List))
          LedgerBlock(kind: kindByTitle[b[0]]!, start: at(date, b[1] as String), end: at(date, b[2] as String), marginMin: marginByTitle[b[0]]),
      ];
    }

    DayLedger run(Map<String, dynamic> v, {int? tripMargin, int? safety}) {
      final st = v['settings'] as Map<String, dynamic>;
      final date = v['date'] as String;
      final w = v['window'] as List;
      return computeDayLedger(
        blocks: blocksOf(v),
        winStart: at(date, w[0] as String),
        winEnd: at(date, w[1] as String),
        tripMargin: tripMargin ?? st['trip_margin_min'] as int,
        safetyPct: safety ?? st['safety_margin_pct'] as int,
      );
    }

    test('الحسابات والفراغ والفتات والتوازن تطابق expected_ledger حرفياً', () {
      final v = vector();
      final exp = v['expected_ledger'] as Map<String, dynamic>;
      final l = run(v);
      final accounts = <String, int>{for (final e in l.kinds.entries) e.key.wire: e.value, if (l.margin > 0) 'margin': l.margin};
      final expAccounts = (exp['accounts'] as Map<String, dynamic>).map((k, x) => MapEntry(k, x as int));
      expect(accounts.length, expAccounts.length);
      for (final k in expAccounts.keys) {
        expect(accounts[k], expAccounts[k], reason: 'account $k');
      }
      expect(l.free, exp['free_min']);
      expect(l.crumbs, exp['crumbs_min']);
      expect(l.windowMin, exp['window_min']);
      expect(l.balanced, exp['balanced']);
      expect(l.balanced, isTrue);
    });

    test('الفجوات (≥ 15 د) مع usable_min تطابق expected_gaps', () {
      final v = vector();
      final l = run(v);
      final exp = (v['expected_gaps'] as List).cast<Map<String, dynamic>>();
      String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
      expect(l.gaps.length, exp.length);
      for (var i = 0; i < exp.length; i++) {
        expect(hm(l.gaps[i].start), exp[i]['start'], reason: 'gap $i start');
        expect(hm(l.gaps[i].end), exp[i]['end'], reason: 'gap $i end');
        expect(l.gaps[i].minutes, exp[i]['minutes'], reason: 'gap $i minutes');
        expect(l.gaps[i].usableMinutes, exp[i]['usable_min'], reason: 'gap $i usable');
      }
    });

    test('المجموع = طول النافذة دائماً (هوامش وهوامش مختلفة ونسب أمان)', () {
      final v = vector();
      for (final m in [0, 5, 15, 40, 200]) {
        for (final sf in [0, 10, 50]) {
          expect(run(v, tripMargin: m, safety: sf).balanced, isTrue, reason: 'margin $m safety $sf');
        }
      }
    });

    test('بلا هامش: لا حساب margin، وكل الدقائق إما حساب أو فراغ أو فتات', () {
      final l = run(vector(), tripMargin: 0);
      expect(l.margin, 0);
      expect(l.balanced, isTrue);
    });

    test('margin_min للروتين يغلب هامش الإعدادات', () {
      final day = DateTime(2026, 11, 16);
      final l = computeDayLedger(
        blocks: [LedgerBlock(kind: BlockKind.commute, start: DateTime(2026, 11, 16, 10), end: DateTime(2026, 11, 16, 11), marginMin: 5)],
        winStart: DateTime(2026, 11, 16, 8), winEnd: DateTime(2026, 11, 16, 14), tripMargin: 30, safetyPct: 0,
      );
      expect(day.day, 16);
      expect(l.margin, 10); // 5 before + 5 after, not 30 + 30
      expect(l.kinds[BlockKind.commute], 60);
      expect(l.balanced, isTrue);
    });

    test('الهوامش تتنازل لكل كتلة وتُقصّ بحدود النافذة', () {
      // commute 08:10-08:40; a lecture starts 08:40 (kills the after-margin); the window starts 08:00 (clips the before-margin to 10)
      final l = computeDayLedger(
        blocks: [
          LedgerBlock(kind: BlockKind.commute, start: DateTime(2026, 11, 16, 8, 10), end: DateTime(2026, 11, 16, 8, 40)),
          LedgerBlock(kind: BlockKind.university, start: DateTime(2026, 11, 16, 8, 40), end: DateTime(2026, 11, 16, 10)),
        ],
        winStart: DateTime(2026, 11, 16, 8), winEnd: DateTime(2026, 11, 16, 10), tripMargin: 30, safetyPct: 10,
      );
      expect(l.margin, 10);
      expect(l.kinds[BlockKind.commute], 30);
      expect(l.kinds[BlockKind.university], 80);
      expect(l.free, 0);
      expect(l.balanced, isTrue);
    });

    test('الأسبق بداية يربح التداخل، والتعادل بترتيب الإدخال', () {
      final l = computeDayLedger(
        blocks: [
          LedgerBlock(kind: BlockKind.course, start: DateTime(2026, 11, 16, 9), end: DateTime(2026, 11, 16, 11)),
          LedgerBlock(kind: BlockKind.commute, start: DateTime(2026, 11, 16, 10), end: DateTime(2026, 11, 16, 12)),
          LedgerBlock(kind: BlockKind.work, start: DateTime(2026, 11, 16, 9), end: DateTime(2026, 11, 16, 9, 30)),
        ],
        winStart: DateTime(2026, 11, 16, 9), winEnd: DateTime(2026, 11, 16, 12), tripMargin: 0, safetyPct: 0,
      );
      expect(l.kinds[BlockKind.course], 120); // first of the two blocks starting at 09:00
      expect(l.kinds[BlockKind.work], isNull);
      expect(l.kinds[BlockKind.commute], 60); // 11:00-12:00 only
    });

    test('الفتات: فجوة أقل من 15 د لا تُحسب فراغاً ولا usable', () {
      final l = computeDayLedger(
        blocks: [
          LedgerBlock(kind: BlockKind.course, start: DateTime(2026, 11, 16, 8), end: DateTime(2026, 11, 16, 9)),
          LedgerBlock(kind: BlockKind.course, start: DateTime(2026, 11, 16, 9, 14), end: DateTime(2026, 11, 16, 10)),
        ],
        winStart: DateTime(2026, 11, 16, 8), winEnd: DateTime(2026, 11, 16, 10), tripMargin: 0, safetyPct: 10,
      );
      expect(l.crumbs, 14);
      expect(l.free, 0);
      expect(l.gaps, isEmpty);
      expect(l.balanced, isTrue);
    });

    test('الحد الأدنى للفجوة من الثابت المشترك: فجوة kMinGapMin فراغ، وأقل منها بدقيقة فتات', () {
      ({int free, int crumbs, int gaps}) run(int gap) {
        final l = computeDayLedger(
          blocks: [
            LedgerBlock(kind: BlockKind.course, start: DateTime(2026, 11, 16, 8), end: DateTime(2026, 11, 16, 9)),
            LedgerBlock(kind: BlockKind.course, start: DateTime(2026, 11, 16, 9).add(Duration(minutes: gap)), end: DateTime(2026, 11, 16, 11)),
          ],
          winStart: DateTime(2026, 11, 16, 8), winEnd: DateTime(2026, 11, 16, 11), tripMargin: 0, safetyPct: 10,
        );
        expect(l.balanced, isTrue);
        return (free: l.free, crumbs: l.crumbs, gaps: l.gaps.length);
      }
      final at = run(kMinGapMin);
      expect(at.free, 15);
      expect(at.crumbs, 0);
      expect(at.gaps, 1);
      final below = run(kMinGapMin - 1);
      expect(below.free, 0);
      expect(below.crumbs, 14);
      expect(below.gaps, 0);
    });

    test('نافذة فارغة أو معكوسة → ميزان صفري', () {
      final l = computeDayLedger(blocks: const [], winStart: DateTime(2026, 11, 16, 10), winEnd: DateTime(2026, 11, 16, 9), tripMargin: 15, safetyPct: 10);
      expect(l.windowMin, 0);
      expect(l.balanced, isTrue);
    });

    test('weekLedger يجمع الأيام ويبقى متوازناً، وهامش routine من DayEngine', () {
      DayEngine d(int day, {Map<String, int> m = const {}}) => DayEngine(
            date: DateTime(2026, 11, day),
            dayStart: DateTime(2026, 11, day, 8),
            dayEnd: DateTime(2026, 11, day, 12),
            routineMargins: m,
            blocks: [block(BlockKind.commute, DateTime(2026, 11, day, 9), DateTime(2026, 11, day, 10), routineId: 'r1')],
          );
      final w = weekLedger([d(14), d(15, m: {'r1': 5})], tripMargin: 15, safetyPct: 10);
      expect(w.windowMin, 480);
      expect(w.kind(BlockKind.commute), 120);
      expect(w.margin, 30 + 10);
      expect(w.balanced, isTrue);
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

  group('المرحلة 3 داخل buildStats', () {
    test('نوم مربوط بالصلاة: الانحراف يُحسب على هدف كل ليلة (العشاء+90)، والمحور بالدقائق', () {
      final anchored = UserSettings(
        id: 's', userId: '', createdAt: t, updatedAt: t,
        bedtimePrayer: PrayerName.isha, bedtimeOffsetMin: 90, bedtimeToleranceMin: 30,
      );
      final s = buildStats(
        settings: anchored, goals: const [], activities: const [], trips: const [], ideas: const [], days: const [],
        sleepLogs: [sleep('2026-11-15T19:55', '2026-11-16T05:20'), sleep('2026-11-16T21:30', '2026-11-17T05:12')],
        prayer: (iso, p) => const {'2026-11-15': '18:20', '2026-11-16': '18:19'}[iso],
        weekStart: ws, today: DateTime(2026, 11, 18),
      );
      expect(s.hasBedtimeTarget, isTrue);
      expect(s.bedtimeAnchored, isTrue);
      expect(s.targetBedtime, isNull); // chart axis in minutes
      expect(s.sleepWindow.nights.map((n) => n.bedtimeDevMin).toList(), [5, 101]);
      expect(s.sleepKpi.value, 50);
    });

    test('نوم ثابت: لا ربط، والمحور بساعة الهدف', () {
      final s = buildStats(
        settings: settings(bed: '23:00'), goals: const [], activities: const [], trips: const [], ideas: const [], days: const [],
        sleepLogs: [sleep('2026-11-15T23:10', '2026-11-16T06:00')], weekStart: ws, today: DateTime(2026, 11, 18),
      );
      expect(s.bedtimeAnchored, isFalse);
      expect(s.targetBedtime, '23:00');
    });

    test('الفراغ في الرؤية 5 هو حساب الفراغ في الميزان (يستثني الهوامش والفتات)', () {
      // window 08:00-18:00 (600 min) per day x1: lecture 09:00-10:00, commute 12:00-13:00 (margin 15+15)
      final day = DateTime(2026, 11, 14);
      final d = DayEngine(
        date: day,
        dayStart: DateTime(2026, 11, 14, 8),
        dayEnd: DateTime(2026, 11, 14, 18),
        blocks: [
          block(BlockKind.university, DateTime(2026, 11, 14, 9), DateTime(2026, 11, 14, 10)),
          block(BlockKind.commute, DateTime(2026, 11, 14, 12), DateTime(2026, 11, 14, 13)),
        ],
      );
      final s = buildStats(
        settings: settings(), goals: const [], activities: [act('x', 60, DateTime(2026, 11, 15))],
        sleepLogs: const [], trips: const [], ideas: const [], days: [d], weekStart: ws, today: DateTime(2026, 11, 16),
      );
      expect(s.ledger.windowMin, 600);
      expect(s.ledger.kind(BlockKind.university), 60);
      expect(s.ledger.kind(BlockKind.commute), 60);
      expect(s.ledger.margin, 30);
      expect(s.ledger.free, 450);
      expect(s.ledger.crumbs, 0);
      expect(s.ledger.balanced, isTrue);
      // free 450 - invested 60 = 390 >= 300 -> idle-free insight with round(390/60)=7 hours (6.5 rounds half up)
      expect(s.insights.any((i) => i.kind == InsightKind.idleFree && i.text.contains('7')), isTrue);
    });
  });
}
