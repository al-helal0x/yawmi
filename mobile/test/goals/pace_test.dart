// OWNER: Member 5. Goals in pages: pace and pages-for-gap against contracts/test_vectors/pages_pace.json (every case).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/goals/pace.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

final DateTime _t = DateTime.utc(2026);

Map<String, dynamic> _vector() {
  for (final p in ['../contracts/test_vectors/pages_pace.json', 'contracts/test_vectors/pages_pace.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('pages_pace.json not found (run flutter test from mobile/)');
}

Activity _act(String id, String goalId, DateTime at, int min, int? pages,
        {ActivityStatus s = ActivityStatus.done, DateTime? deleted}) =>
    Activity(
        id: id, userId: '', createdAt: _t, updatedAt: _t, deletedAt: deleted, goalId: goalId, title: 'x',
        domain: GoalDomain.reading, startedAt: at.toUtc(), durationMin: min, status: s, pages: pages);

void main() {
  final doc = _vector();

  group('pages_pace.json: pace_tenths', () {
    for (final c in (doc['pace'] as List)) {
      final m = Map<String, dynamic>.from(c as Map);
      test(m['name'] as String, () {
        final acts = [
          for (final a in (m['activities'] as List)) PaceSample(minutes: (a as Map)['minutes'] as int, pages: a['pages'] as int),
        ];
        expect(paceTenths(acts), m['tenths']);
      });
    }
  });

  group('pages_pace.json: pages_for_gap', () {
    for (final c in (doc['pages_for_gap'] as List)) {
      final m = Map<String, dynamic>.from(c as Map);
      test('gap ${m['gap_min']} at ${m['tenths']}', () {
        expect(pagesForGap(m['gap_min'] as int, m['tenths'] as int), m['pages']);
      });
    }
  });

  group('paceSamplesOfGoal: آخر 28 يوماً من أنشطة الهدف المنجزة', () {
    final now = DateTime(2026, 11, 20, 10);
    test('يُحسب المنجز غير المحذوف ذو الدقائق والصفحات فقط', () {
      final acts = [
        _act('1', 'g', DateTime(2026, 11, 19, 9), 30, 10),
        _act('2', 'g', DateTime(2026, 10, 23, 9), 30, 11), // 28 days ago: counts
        _act('3', 'g', DateTime(2026, 10, 22, 9), 30, 50), // 29 days ago: no
        _act('4', 'g', DateTime(2026, 11, 19, 9), 30, null), // no pages
        _act('5', 'g', DateTime(2026, 11, 19, 9), 30, 0), // 0 pages
        _act('6', 'g', DateTime(2026, 11, 19, 9), 30, 9, s: ActivityStatus.planned),
        _act('7', 'g', DateTime(2026, 11, 19, 9), 30, 9, deleted: DateTime(2026, 11, 19)),
        _act('8', 'other', DateTime(2026, 11, 19, 9), 30, 9),
        _act('9', 'g', DateTime(2026, 11, 21, 9), 30, 9), // future
      ];
      final s = paceSamplesOfGoal(acts, 'g', now);
      expect(s.length, 2);
      expect(paceTenthsOfGoal(acts, 'g', now), 210); // 60 min, 21 pages
    });

    test('بلا سرعة: لا قيمة', () {
      expect(paceTenthsOfGoal(const [], 'g', now), isNull);
    });
  });

  group('وحدة الهدف', () {
    Goal g(String unit) => Goal.create(title: 't', unit: unit);
    test('الدقائق والصفحات', () {
      expect([goalUsesMinutes(g('minutes')), goalUsesPages(g('minutes'))], [true, false]);
      expect([goalUsesMinutes(g('pages')), goalUsesPages(g('pages'))], [false, true]);
      expect([goalUsesMinutes(g('both')), goalUsesPages(g('both'))], [true, true]);
      expect([goalUsesMinutes(g('weird')), goalUsesPages(g('weird'))], [true, false]);
    });
  });
}
