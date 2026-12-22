// OWNER: Member 5. Goals in pages: progress, quick log and gap suggestions. A minutes goal keeps its old numbers.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/goals/goal_progress.dart';
import 'package:yawmi/features/goals/pages_strings.dart';
import 'package:yawmi/features/goals/quick_log.dart';
import 'package:yawmi/features/goals/suggest_for_gap.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final DateTime _t = DateTime.utc(2026);
final DateTime _ws = DateTime(2026, 11, 14); // Saturday
final DateTime _now = DateTime(2026, 11, 17, 10);

Goal _goal(String id, {String unit = 'minutes', int min = 0, int pages = 0, GoalDomain d = GoalDomain.reading}) => Goal(
    id: id, userId: '', createdAt: _t, updatedAt: _t, title: 'هدف $id', weeklyTargetMin: min, weeklyTargetPages: pages, unit: unit,
    active: true, domain: d);

Activity _act(String id, String goalId, DateTime at, int min, {int? pages, ActivityStatus s = ActivityStatus.done}) => Activity(
    id: id, userId: '', createdAt: _t, updatedAt: _t, goalId: goalId, title: 'x', domain: GoalDomain.reading,
    startedAt: at.toUtc(), durationMin: min, status: s, pages: pages);

void main() {
  group('GoalProgress', () {
    test('هدف دقائق: القيم القديمة نفسها (حتى لو سُجّلت صفحات)', () {
      final g = _goal('a', min: 100);
      final p = computeProgress([g], [_act('1', 'a', DateTime(2026, 11, 15, 9), 40, pages: 12)], _ws, now: _now).single;
      expect([p.doneMin, p.target, p.remaining, p.fraction, p.completed], [40, 100, 60, 0.4, false]);
      expect([p.targetPages, p.donePages > 0, p.usesPages], [0, true, false]);
    });

    test('هدف دقائق بلا هدف: 0 وغير مكتمل كما كان', () {
      final p = computeProgress([_goal('a')], const [], _ws, now: _now).single;
      expect([p.fraction, p.completed], [0.0, false]);
    });

    test('هدف صفحات: الحلقة من الصفحات والدقائق غير مطلوبة', () {
      final g = _goal('b', unit: 'pages', pages: 200);
      final acts = [_act('1', 'b', DateTime(2026, 11, 15, 9), 30, pages: 50), _act('2', 'b', DateTime(2026, 11, 16, 9), 30)];
      final p = computeProgress([g], acts, _ws, now: _now).single;
      expect([p.target, p.targetPages, p.donePages, p.remainingPages, p.fraction, p.completed], [0, 200, 50, 150, 0.25, false]);
    });

    test('هدف صفحات يكتمل عند بلوغ الصفحات', () {
      final g = _goal('b', unit: 'pages', pages: 40);
      final p = computeProgress([g], [_act('1', 'b', DateTime(2026, 11, 15), 30, pages: 45)], _ws, now: _now).single;
      expect([p.completed, p.fraction], [true, 1.0]);
    });

    test('الاثنان: شريطان، والحلقة من الدقائق، والاكتمال يحتاج الاثنين', () {
      final g = _goal('c', unit: 'both', min: 100, pages: 100);
      final acts = [_act('1', 'c', DateTime(2026, 11, 15, 9), 100, pages: 30)];
      final p = computeProgress([g], acts, _ws, now: _now).single;
      expect([p.minutesFraction, p.pagesFraction, p.fraction, p.completed], [1.0, 0.3, 1.0, false]);
      final p2 = computeProgress([g], [...acts, _act('2', 'c', DateTime(2026, 11, 16, 9), 5, pages: 70)], _ws, now: _now).single;
      expect(p2.completed, isTrue);
    });

    test('الاثنان بلا هدف دقائق: الحلقة من الصفحات', () {
      final g = _goal('c', unit: 'both', min: 0, pages: 100);
      final p = computeProgress([g], [_act('1', 'c', DateTime(2026, 11, 15), 10, pages: 25)], _ws, now: _now).single;
      expect(p.fraction, 0.25);
    });

    test('صفحات اليوم', () {
      final g = _goal('b', unit: 'pages', pages: 200);
      final acts = [_act('1', 'b', DateTime(2026, 11, 17, 8), 30, pages: 7), _act('2', 'b', DateTime(2026, 11, 16, 8), 30, pages: 9)];
      final p = computeProgress([g], acts, _ws, now: _now).single;
      expect([p.todayPages, p.donePages], [7, 16]);
    });
  });

  group('الإنجاز السريع: حقل الصفحات', () {
    test('فارغ أو 0 = لا شيء مسجّل', () {
      expect(parseQuickPages(''), isNull);
      expect(parseQuickPages('   '), isNull);
      expect(parseQuickPages('0'), isNull);
      expect(isPagesInputValid(''), isTrue);
      expect(isPagesInputValid('0'), isTrue);
    });

    test('رقم صحيح من 1 إلى 9999 (وأرقام عربية)', () {
      expect(parseQuickPages('12'), 12);
      expect(parseQuickPages('١٢'), 12);
      expect(parseQuickPages('9999'), 9999);
      expect(parseQuickPages('10000'), isNull);
      expect(isPagesInputValid('10000'), isFalse);
      expect(isPagesInputValid('abc'), isFalse);
      expect(isPagesInputValid('-3'), isFalse);
    });

    test('quickLogActivity يخزّن الصفحات في activities.pages', () {
      final g = _goal('b', unit: 'pages', pages: 200);
      final a = quickLogActivity(g, 20, now: _now, pages: 8);
      expect([a.pages, a.durationMin, a.status], [8, 20, ActivityStatus.done]);
      expect(a.toJson()['pages'], 8);
      expect(quickLogActivity(g, 20, now: _now).pages, isNull);
    });

    test('parseQuickMinutes لم يتغير', () {
      expect(parseQuickMinutes('15'), 15);
      expect(parseQuickMinutes('٢٠'), 20);
      expect(parseQuickMinutes('0'), isNull);
      expect(parseQuickMinutes('1441'), isNull);
    });
  });

  group('اقتراحات الفراغ بالصفحات', () {
    // 60 min and 21 pages in the last 28 days => pace 210 tenths per hour
    List<Activity> pace(String goalId) => [
          _act('p1', goalId, DateTime(2026, 11, 10, 20), 30, pages: 10),
          _act('p2', goalId, DateTime(2026, 11, 11, 20), 30, pages: 11),
        ];

    test('هدف «الاثنان» بسرعة معروفة: ≈ N صفحة في السبب والمدة والترتيب كما هي', () {
      final g = _goal('a', unit: 'both', min: 300, pages: 100);
      final r = suggestForGap(gapMin: 60, goals: [g], activities: pace('a'), weekStart: _ws, now: _now).single;
      expect(r.reason, 'متبقي لك 300 دقيقة من هدف القراءة هذا الأسبوع — ${PagesStrings.approxPages(21)}');
      expect(r.minutes, 60);
    });

    test('الأنشطة قبل الأسبوع تعطي السرعة ولا تُنقص المتبقي', () {
      final g = _goal('a', unit: 'both', min: 100, pages: 100);
      final r = suggestForGap(gapMin: 45, goals: [g], activities: pace('a'), weekStart: _ws, now: _now).single;
      expect(r.reason.endsWith('≈ 15 صفحة'), isTrue); // 45 * 210 / 600 = 15
    });

    test('بلا سرعة: لا رقم ولا تلفيق', () {
      final g = _goal('a', unit: 'both', min: 100, pages: 100);
      final r = suggestForGap(gapMin: 45, goals: [g], activities: const [], weekStart: _ws, now: _now).single;
      expect(r.reason, 'متبقي لك 100 دقيقة من هدف القراءة هذا الأسبوع');
    });

    test('هدف دقائق: السبب والنتيجة كما كانا حتى مع صفحات مسجّلة', () {
      final g = _goal('a', min: 100);
      final r = suggestForGap(gapMin: 45, goals: [g], activities: pace('a'), weekStart: _ws, now: _now).single;
      expect(r.reason, 'متبقي لك 100 دقيقة من هدف القراءة هذا الأسبوع');
    });

    test('هدف صفحات فقط: يُقترح بالصفحات المتبقية مع تقدير السرعة', () {
      final g = _goal('b', unit: 'pages', pages: 100);
      final acts = [...pace('b'), _act('w', 'b', DateTime(2026, 11, 15, 9), 20, pages: 20)];
      final r = suggestForGap(gapMin: 60, goals: [g], activities: acts, weekStart: _ws, now: _now).single;
      expect(r.reason, 'متبقٍ لك 80 صفحة من هدف القراءة هذا الأسبوع — ≈ 30 صفحة'); // pace: 80 min, 41 pages => 308 tenths; 60 * 308 / 600 = 30
      expect(r.minutes, 60);
    });

    test('هدف صفحات فقط بلا سرعة: الدقائق وحدها', () {
      final g = _goal('b', unit: 'pages', pages: 100);
      final r = suggestForGap(gapMin: 60, goals: [g], activities: const [], weekStart: _ws, now: _now).single;
      expect(r.reason, 'متبقٍ لك 100 صفحة من هدف القراءة هذا الأسبوع');
      expect(r.minutes, 60);
    });

    test('هدف صفحات مكتمل لا يُقترح', () {
      final g = _goal('b', unit: 'pages', pages: 20);
      final acts = [_act('w', 'b', DateTime(2026, 11, 15, 9), 20, pages: 20)];
      expect(suggestForGap(gapMin: 60, goals: [g], activities: acts, weekStart: _ws, now: _now), isEmpty);
    });

    test('الترتيب لم يتغير: هدف دقائق متأخر يسبق هدف صفحات أقل تأخراً', () {
      final a = _goal('a', min: 100, d: GoalDomain.other); // score 1.0
      final b = _goal('b', unit: 'pages', pages: 100, d: GoalDomain.other); // 0.5 after 50 pages
      final acts = [_act('w', 'b', DateTime(2026, 11, 15, 9), 20, pages: 50)];
      final r = suggestForGap(gapMin: 45, goals: [b, a], activities: acts, weekStart: _ws, now: _now);
      expect([for (final s in r) s.goalId], ['a', 'b']);
    });
  });
}
