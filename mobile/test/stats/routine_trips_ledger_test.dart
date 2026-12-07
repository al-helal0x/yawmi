// OWNER: Member 5. Rule T x rule A: the trip legs derived from a routine are real blocks, so /stats and its ledger count
// them exactly like the day screen — runs contracts/test_vectors/routine_trips.json `ledger_case`.
// The engine (`resolveDay`, `computeLedger`) is only READ here (Member 4's files are not touched).
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/ledger.dart' as day_ledger; // the day screen's ledger
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/features/stats/stats_compute.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

const _stamp = '2026-01-01T00:00:00Z';

Map<String, dynamic> _vector() {
  for (final p in ['../contracts/test_vectors/routine_trips.json', 'contracts/test_vectors/routine_trips.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('routine_trips.json not found (run flutter test from mobile/)');
}

Routine _routine(Map<String, dynamic> j) => Routine.fromJson({'created_at': _stamp, 'updated_at': _stamp, ...j});
CalEvent _event(Map<String, dynamic> j) => CalEvent.fromJson({
      'created_at': _stamp, 'updated_at': _stamp, ...j,
      'starts_at': DateTime.parse(j['starts_at'] as String).toUtc().toIso8601String(),
      'ends_at': DateTime.parse(j['ends_at'] as String).toUtc().toIso8601String(),
    });
PrayerDay _prayer(Map<String, dynamic> times, String date) => PrayerDay.fromJson({
      'id': 'p-$date', 'created_at': _stamp, 'updated_at': _stamp, 'date': date, 'latitude': 0, 'longitude': 0, 'method': 3,
      'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20',
      ...times,
    });
DateTime _at(String date, String hm) {
  final d = date.split('-').map(int.parse).toList();
  final h = hm.split(':').map(int.parse).toList();
  return DateTime(d[0], d[1], d[2], h[0], h[1]);
}

void main() {
  final v = _vector();
  final routines = [for (final r in v['routines'] as List) _routine(r as Map<String, dynamic>)];
  final events = [for (final e in v['events'] as List) _event(e as Map<String, dynamic>)];
  final lc = v['ledger_case'] as Map<String, dynamic>;
  final date = lc['date'] as String;
  final window = (lc['window'] as List).cast<String>();
  final tripMargin = lc['trip_margin_min'] as int;
  final safety = lc['safety_margin_pct'] as int;
  final expected = lc['expected_ledger'] as Map<String, dynamic>;
  final expAccounts = (expected['accounts'] as Map<String, dynamic>).map((k, x) => MapEntry(k, x as int));

  final settings = UserSettings.fromJson({'id': 's', 'created_at': _stamp, 'updated_at': _stamp, 'trip_margin_min': tripMargin, 'safety_margin_pct': safety});
  final times = (v['prayer_times'] as Map<String, dynamic>)[date] as Map<String, dynamic>;
  final blocks = resolveDay(DateTime.parse(date), routines, events, _prayer(times, date), settings);
  final winStart = _at(date, window[0]);
  final winEnd = _at(date, window[1]);
  final margins = {for (final r in routines) if (r.marginMin != null) r.id: r.marginMin!};
  final day = DayEngine(date: DateTime.parse(date), blocks: blocks, dayStart: winStart, dayEnd: winEnd, routineMargins: margins);

  test('الأساس: محرك الجدول يشتق رحلتي الروتين كتلاً حقيقية (الذهاب 06:35–08:35 والعودة)', () {
    final commutes = blocks.where((b) => b.kind == BlockKind.commute).toList();
    expect(commutes.length, 2, reason: 'to + back legs; the orphan leg is hidden');
    expect(blocks.where((b) => b.kind == BlockKind.university).length, 1);
  });

  test('ميزان الإحصاءات = expected_ledger حرفياً (مواصلات 240 وجامعة 370 وهامش 30 وفراغ 400)', () {
    final l = dayLedger(day, tripMargin: tripMargin, safetyPct: safety);
    final accounts = <String, int>{for (final e in l.kinds.entries) e.key.wire: e.value, if (l.margin > 0) 'margin': l.margin};
    expect(accounts.length, expAccounts.length);
    for (final k in expAccounts.keys) {
      expect(accounts[k], expAccounts[k], reason: 'account $k');
    }
    expect(l.kinds[BlockKind.commute], 240);
    expect(l.kinds[BlockKind.university], 370);
    expect(l.margin, 30);
    expect(l.free, 400);
    expect(l.free, expected['free_min']);
    expect(l.crumbs, expected['crumbs_min']);
    expect(l.windowMin, expected['window_min']);
    expect(l.balanced, expected['balanced']);
  });

  test('الفجوات مع usable_min تطابق expected_gaps', () {
    final l = dayLedger(day, tripMargin: tripMargin, safetyPct: safety);
    final exp = (lc['expected_gaps'] as List).cast<Map<String, dynamic>>();
    String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    expect(l.gaps.length, exp.length);
    for (var i = 0; i < exp.length; i++) {
      expect(hm(l.gaps[i].start), exp[i]['start']);
      expect(hm(l.gaps[i].end), exp[i]['end']);
      expect(l.gaps[i].minutes, exp[i]['minutes']);
      expect(l.gaps[i].usableMinutes, exp[i]['usable_min']);
    }
  });

  test('تطابق صفحة اليوم: ميزان المحرك (computeLedger) والإحصاءات يعطيان الحسابات نفسها', () {
    final theirs = day_ledger.computeLedger(blocks, winStart, winEnd,
        tripMarginMin: tripMargin, safetyMarginPct: safety, marginMinOf: (b) => b.routineId == null ? null : margins[b.routineId]);
    final mine = dayLedger(day, tripMargin: tripMargin, safetyPct: safety);
    expect(mine.free, theirs.freeMin);
    expect(mine.crumbs, theirs.crumbsMin);
    expect(mine.windowMin, theirs.windowMin);
    final mineAccounts = <String, int>{for (final e in mine.kinds.entries) e.key.wire: e.value, if (mine.margin > 0) 'margin': mine.margin};
    expect(mineAccounts.length, theirs.accounts.length);
    for (final k in theirs.accounts.keys) {
      expect(mineAccounts[k], theirs.accounts[k], reason: 'account $k');
    }
  });

  test('الأسبوع في buildStats: الرحلتان داخل ledger والمواصلات (حين لا رحلات مسجّلة) 240', () {
    final s = buildStats(
      settings: settings, goals: const [], activities: const [], sleepLogs: const [], trips: const [], ideas: const [],
      days: [day], weekStart: DateTime(2026, 11, 14), today: DateTime(2026, 11, 17),
    );
    expect(s.ledger.kind(BlockKind.commute), 240);
    expect(s.ledger.kind(BlockKind.university), 370);
    expect(s.ledger.margin, 30);
    expect(s.ledger.free, 400);
    expect(s.ledger.balanced, isTrue);
    expect(s.commuteKpi.value, 240); // commute hours fall back to the schedule's commute blocks (legs included)
  });

  test('بلا الرحلتين المشتقتين لا تُحسب المواصلات (الأساس يثبت أن الاختبار يلتقط الفرق)', () {
    final noLegs = [for (final r in routines) if (r.anchorRoutineId == null) r];
    final b = resolveDay(DateTime.parse(date), noLegs, events, _prayer(times, date), settings);
    final l = dayLedger(DayEngine(date: DateTime.parse(date), blocks: b, dayStart: winStart, dayEnd: winEnd, routineMargins: margins),
        tripMargin: tripMargin, safetyPct: safety);
    expect(l.kinds[BlockKind.commute] ?? 0, 0);
    expect(l.margin, 0);
  });

  test('رحلة العودة تنتقل مع الأصل: الأحد (روتين يومي 15 نوفمبر) والإلغاء حين يُتخطى الأصل', () {
    // 2026-11-23: the anchor is skipped -> both legs vanish -> no commute account at all that day
    final skipDate = '2026-11-23';
    final b = resolveDay(DateTime.parse(skipDate), routines, events, _prayer((v['prayer_times'] as Map<String, dynamic>)[skipDate] as Map<String, dynamic>, skipDate), settings);
    final l = dayLedger(
      DayEngine(date: DateTime.parse(skipDate), blocks: b, dayStart: _at(skipDate, '05:10'), dayEnd: _at(skipDate, '22:30'), routineMargins: margins),
      tripMargin: tripMargin, safetyPct: safety,
    );
    expect(l.kinds[BlockKind.commute] ?? 0, 0);
    expect(l.balanced, isTrue);
  });
}
