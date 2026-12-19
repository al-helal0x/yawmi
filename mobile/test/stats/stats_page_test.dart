// OWNER: Member 5. The dashboard page on the phone: it always shows its title (data, empty data, load problem),
// and the load problem is a neutral Arabic message with a retry button.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/stats/stats_compute.dart';
import 'package:yawmi/features/stats/stats_page.dart';
import 'package:yawmi/features/stats/stats_providers.dart';
import 'package:yawmi/features/stats/stats_strings.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final DateTime _t = DateTime.utc(2026);
final DateTime _ws = DateTime(2026, 11, 14);

UserSettings _settings() => UserSettings(id: 's', userId: '', createdAt: _t, updatedAt: _t);

StatsData _empty() => buildStats(
      settings: _settings(), goals: const [], activities: const [], sleepLogs: const [], trips: const [], ideas: const [],
      days: const [], weekStart: _ws, today: DateTime(2026, 11, 16),
    );

StatsData _sample() {
  final goal = Goal(id: 'g', userId: '', createdAt: _t, updatedAt: _t, title: 'قراءة', weeklyTargetMin: 100, active: true, domain: GoalDomain.reading);
  final act = Activity(
      id: 'a', userId: '', createdAt: _t, updatedAt: _t, goalId: 'g', title: 'x', domain: GoalDomain.reading,
      startedAt: DateTime(2026, 11, 15, 9).toUtc(), durationMin: 40, status: ActivityStatus.done);
  final day = DayEngine(
    date: DateTime(2026, 11, 16),
    blocks: [
      ResolvedBlock(title: 'محاضرة', kind: BlockKind.course, start: DateTime(2026, 11, 16, 8), end: DateTime(2026, 11, 16, 10)),
      ResolvedBlock(title: 'صلاة', kind: BlockKind.prayer, start: DateTime(2026, 11, 16, 11, 40), end: DateTime(2026, 11, 16, 12, 30)),
    ],
    dayStart: DateTime(2026, 11, 16, 5),
    dayEnd: DateTime(2026, 11, 16, 22),
  );
  return buildStats(
    settings: _settings(), goals: [goal], activities: [act], sleepLogs: const [], trips: const [], ideas: const [],
    days: [day], weekStart: _ws, today: DateTime(2026, 11, 16),
  );
}

Widget _app(Override o) => ProviderScope(
      overrides: [o],
      child: const MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: StatsPage())),
    );

void main() {
  testWidgets('بيانات تجريبية: العنوان يظهر والصلاة بتسميتها الجديدة', (tester) async {
    await tester.pumpWidget(_app(statsDataProvider.overrideWith((ref) async => _sample())));
    await tester.pumpAndSettle();
    expect(find.text(StatsStrings.title), findsOneWidget);
    expect(find.text(StatsStrings.loadProblem), findsNothing);
    expect(find.textContaining('الصلاة وما يتصل بها'), findsOneWidget);
  });

  testWidgets('بيانات فارغة: العنوان يظهر دون خطأ', (tester) async {
    await tester.pumpWidget(_app(statsDataProvider.overrideWith((ref) async => _empty())));
    await tester.pumpAndSettle();
    expect(find.text(StatsStrings.title), findsOneWidget);
    expect(find.text(StatsStrings.loadProblem), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('خطأ في التحميل: نص عربي محايد وزر إعادة المحاولة (لا نص الاستثناء)', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_app(statsDataProvider.overrideWith((ref) async {
      calls++;
      if (calls == 1) throw StateError('boom-internal-detail');
      return _empty();
    })));
    await tester.pumpAndSettle();
    expect(find.text(StatsStrings.title), findsOneWidget);
    expect(find.text(StatsStrings.loadProblem), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);
    expect(find.text(StatsStrings.retry), findsOneWidget);

    await tester.tap(find.text(StatsStrings.retry));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text(StatsStrings.loadProblem), findsNothing);
    expect(find.text(StatsStrings.title), findsOneWidget);
  });

  group('orDefault: مصدر معطّل أو بطيء لا يعلّق اللوحة', () {
    test('خطأ يعطي القيمة الاحتياطية', () async {
      expect(await orDefault<List<int>>(Future<List<int>>.error(StateError('x')), <int>[]), isEmpty);
    });

    test('مصدر لا يرد أبداً يعطي القيمة الاحتياطية بعد المهلة', () async {
      final never = Completer<List<int>>().future;
      final r = await orDefault<List<int>>(never, <int>[7], timeout: const Duration(milliseconds: 50));
      expect(r, [7]);
    });

    test('مصدر سليم يعطي قيمته', () async {
      expect(await orDefault<int>(Future<int>.value(3), 0), 3);
    });
  });
}
