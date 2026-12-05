// OWNER: Member 5. Runs contracts/test_vectors/sleep_adherence.json (shared with the web).
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/sleep/sleep_adherence.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

Map<String, dynamic> _loadVector() {
  for (final p in ['../contracts/test_vectors/sleep_adherence.json', 'contracts/test_vectors/sleep_adherence.json']) {
    final f = File(p);
    if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }
  throw StateError('sleep_adherence.json not found (run flutter test from mobile/)');
}

UserSettings _settings(Map<String, dynamic> s) => UserSettings(
      id: 's', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
      targetBedtime: s['target_bedtime'] as String?,
      bedtimeToleranceMin: (s['bedtime_tolerance_min'] as int?) ?? 30,
      targetWakeTime: s['target_wake_time'] as String?,
      wakeToleranceMin: (s['wake_tolerance_min'] as int?) ?? 30,
    );

SleepLog _log(int i, Map<String, dynamic> l) => SleepLog(
      id: 'l$i', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
      sleepStart: DateTime.parse(l['sleep_start'] as String), // naive => local, like the web vector
      sleepEnd: DateTime.parse(l['sleep_end'] as String),
    );

void main() {
  final cases = (_loadVector()['cases'] as List).cast<Map<String, dynamic>>();

  test('المتجه المشترك: كل الحالات تطابق المتوقع حرفياً', () {
    expect(cases.isNotEmpty, isTrue);
    for (var c = 0; c < cases.length; c++) {
      final cs = cases[c];
      final exp = cs['expected'] as Map<String, dynamic>;
      final logs = [for (var i = 0; i < (cs['logs'] as List).length; i++) _log(i, (cs['logs'] as List)[i] as Map<String, dynamic>)];
      final r = sleepAdherence(_settings(cs['settings'] as Map<String, dynamic>), logs);

      final expNights = (exp['nights'] as List).cast<Map<String, dynamic>>();
      expect(r.nights.length, expNights.length, reason: 'case $c nights');
      for (var i = 0; i < expNights.length; i++) {
        final e = expNights[i];
        final n = r.nights[i];
        expect(n.nightDate, e['night_date'], reason: 'case $c night $i date');
        expect(n.durationMin, e['duration_min'], reason: 'case $c night $i duration');
        if (e.containsKey('bedtime_dev_min')) expect(n.bedtimeDevMin, e['bedtime_dev_min'], reason: 'case $c night $i bed dev');
        if (e.containsKey('bedtime_met')) expect(n.bedtimeMet, e['bedtime_met'], reason: 'case $c night $i bed met');
        if (e.containsKey('wake_dev_min')) expect(n.wakeDevMin, e['wake_dev_min'], reason: 'case $c night $i wake dev');
        if (e.containsKey('wake_met')) expect(n.wakeMet, e['wake_met'], reason: 'case $c night $i wake met');
      }
      if (exp.containsKey('tracked_nights')) expect(r.trackedNights, exp['tracked_nights'], reason: 'case $c tracked');
      if (exp.containsKey('bedtime_met_nights')) expect(r.bedtimeMetNights, exp['bedtime_met_nights'], reason: 'case $c met');
      if (exp.containsKey('bedtime_rate_pct')) expect(r.bedtimeRatePct, exp['bedtime_rate_pct'], reason: 'case $c rate');
      if (exp.containsKey('avg_bedtime_dev_min')) expect(r.avgBedtimeDevMin, exp['avg_bedtime_dev_min'], reason: 'case $c avg');
      if (exp.containsKey('bedtime_streak')) expect(r.bedtimeStreak, exp['bedtime_streak'], reason: 'case $c streak');
      if (exp.containsKey('wake_met_nights')) expect(r.wakeMetNights, exp['wake_met_nights'], reason: 'case $c wake met');
    }
  });

  test('بلا target_bedtime: لا حقول bedtime، والليالي تُحصى', () {
    final r = sleepAdherence(
      _settings({}),
      [_log(0, {'sleep_start': '2026-11-09T23:10', 'sleep_end': '2026-11-10T05:20'})],
    );
    expect(r.trackedNights, 1);
    expect(r.bedtimeRatePct, isNull);
    expect(r.bedtimeStreak, isNull);
    expect(r.nights.first.bedtimeDevMin, isNull);
  });

  test('القيلولة (<180 د) تُهمل، والليالي الناقصة لا تدخل المقام', () {
    final r = sleepAdherence(_settings({'target_bedtime': '23:00'}), [
      _log(0, {'sleep_start': '2026-11-09T15:00', 'sleep_end': '2026-11-09T17:00'}),
      _log(1, {'sleep_start': '2026-11-09T23:00', 'sleep_end': '2026-11-10T05:00'}),
    ]);
    expect(r.trackedNights, 1);
    expect(r.bedtimeRatePct, 100);
  });

  test('السلسلة: ليلة ناقصة بين ليلتين محققتين تقطعها', () {
    final r = sleepAdherence(_settings({'target_bedtime': '23:00'}), [
      _log(0, {'sleep_start': '2026-11-09T23:00', 'sleep_end': '2026-11-10T05:00'}),
      // 11-10 night missing
      _log(1, {'sleep_start': '2026-11-11T23:00', 'sleep_end': '2026-11-12T05:00'}),
      _log(2, {'sleep_start': '2026-11-12T23:10', 'sleep_end': '2026-11-13T05:00'}),
    ]);
    expect(r.bedtimeStreak, 2);
  });

  test('الهامش متماثل: المبكر الزائد غير محقق، والحد بالضبط محقق', () {
    final r = sleepAdherence(_settings({'target_bedtime': '23:00', 'bedtime_tolerance_min': 30}), [
      _log(0, {'sleep_start': '2026-11-09T22:30', 'sleep_end': '2026-11-10T05:00'}), // -30 => met
      _log(1, {'sleep_start': '2026-11-10T22:29', 'sleep_end': '2026-11-11T05:00'}), // -31 => not met
    ]);
    expect(r.nights[0].bedtimeMet, true);
    expect(r.nights[1].bedtimeMet, false);
  });

  test('adherenceInRange يعيد حساب الملخص لنطاق جزئي', () {
    final s = _settings({'target_bedtime': '23:00'});
    final full = sleepAdherence(s, [
      _log(0, {'sleep_start': '2026-11-09T23:00', 'sleep_end': '2026-11-10T05:00'}),
      _log(1, {'sleep_start': '2026-11-10T23:50', 'sleep_end': '2026-11-11T07:00'}),
    ]);
    final sub = adherenceInRange(full, '2026-11-09', '2026-11-09', hasBedtime: true, hasWake: false);
    expect(full.trackedNights, 2);
    expect(full.bedtimeRatePct, 50);
    expect(sub.trackedNights, 1);
    expect(sub.bedtimeRatePct, 100);
  });

  // ---------------------------------------------------------------- rule S (phase 3)
  group('القاعدة S: النوم المربوط بالصلاة (sleep_anchor.json)', () {
    Map<String, dynamic> anchorVector() {
      for (final p in ['../contracts/test_vectors/sleep_anchor.json', 'contracts/test_vectors/sleep_anchor.json']) {
        final f = File(p);
        if (f.existsSync()) return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      }
      throw StateError('sleep_anchor.json not found (run flutter test from mobile/)');
    }

    UserSettings anchorSettings(Map<String, dynamic> s) => UserSettings(
          id: 's', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
          targetBedtime: s['target_bedtime'] as String?,
          targetWakeTime: s['target_wake_time'] as String?,
          bedtimeToleranceMin: s['bedtime_tolerance_min'] as int,
          wakeToleranceMin: s['wake_tolerance_min'] as int,
          bedtimePrayer: s['bedtime_prayer'] == null ? null : PrayerName.fromWire(s['bedtime_prayer'] as String),
          bedtimeOffsetMin: s['bedtime_offset_min'] as int,
          wakePrayer: s['wake_prayer'] == null ? null : PrayerName.fromWire(s['wake_prayer'] as String),
          wakeOffsetMin: s['wake_offset_min'] as int,
        );

    PrayerTimeLookup lookupOf(Map<String, dynamic> times) => (iso, p) {
          final day = times[iso] as Map<String, dynamic>?;
          return day?[p.wire] as String?;
        };

    List<SleepLog> anchorLogs(Map<String, dynamic> v) =>
        [for (var i = 0; i < (v['logs'] as List).length; i++) _log(i, (v['logs'] as List)[i] as Map<String, dynamic>)];

    void check(String label, Adherence r, List expected, List logsJson) {
      expect(r.nights.length, expected.length, reason: '$label nights');
      for (var i = 0; i < expected.length; i++) {
        final e = expected[i] as Map<String, dynamic>;
        final n = r.nights[i];
        expect(n.nightDate, e['night_date'], reason: '$label night $i date');
        expect(n.bedtimeDevMin, e['bedtime_dev_min'], reason: '$label night $i bed dev');
        expect(n.bedtimeMet, e['bedtime_met'], reason: '$label night $i bed met');
        expect(n.wakeDevMin, e['wake_dev_min'], reason: '$label night $i wake dev');
        expect(n.wakeMet, e['wake_met'], reason: '$label night $i wake met');
      }
    }

    test('الهدف المربوط (العشاء+90، الفجر+0) يطابق expected_anchored حرفياً', () {
      final v = anchorVector();
      final r = sleepAdherence(anchorSettings(v['settings_anchored'] as Map<String, dynamic>), anchorLogs(v),
          prayer: lookupOf(v['prayer_times'] as Map<String, dynamic>));
      check('anchored', r, v['expected_anchored'] as List, v['logs'] as List);
    });

    test('إن كان *_prayer فارغاً فالقاعدة الثابتة بلا تغيير (expected_fixed)', () {
      final v = anchorVector();
      final r = sleepAdherence(anchorSettings(v['settings_fixed'] as Map<String, dynamic>), anchorLogs(v),
          prayer: lookupOf(v['prayer_times'] as Map<String, dynamic>));
      check('fixed', r, v['expected_fixed'] as List, v['logs'] as List);
      // and the prayer lookup is irrelevant for fixed targets
      final noLookup = sleepAdherence(anchorSettings(v['settings_fixed'] as Map<String, dynamic>), anchorLogs(v));
      check('fixed/no lookup', noLookup, v['expected_fixed'] as List, v['logs'] as List);
    });

    test('الهدف يتحرك مع أوقات الصلاة: الليلة نفسها بعشاءين مختلفين تعطي انحرافين مختلفين', () {
      final v = anchorVector();
      final s = anchorSettings(v['settings_anchored'] as Map<String, dynamic>);
      final logs = [_log(0, {'sleep_start': '2026-11-15T19:55', 'sleep_end': '2026-11-16T05:20'})];
      final a = sleepAdherence(s, logs, prayer: (iso, p) => p == PrayerName.isha ? '18:20' : '05:10');
      final b = sleepAdherence(s, logs, prayer: (iso, p) => p == PrayerName.isha ? '18:50' : '05:10');
      expect(a.nights.first.bedtimeDevMin, 5);
      expect(b.nights.first.bedtimeDevMin, -25);
    });

    test('إزاحة سالبة وهدف بعد منتصف الليل (العشاء 22:30 + 120 = 00:30 من اليوم التالي)', () {
      final s = UserSettings(
        id: 's', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
        bedtimePrayer: PrayerName.isha, bedtimeOffsetMin: 120, wakePrayer: PrayerName.fajr, wakeOffsetMin: -15,
      );
      final r = sleepAdherence(
        s,
        [_log(0, {'sleep_start': '2026-11-16T00:40', 'sleep_end': '2026-11-16T05:00'}),
         _log(1, {'sleep_start': '2026-11-16T23:50', 'sleep_end': '2026-11-17T06:00'})],
        prayer: (iso, p) => p == PrayerName.isha ? '22:30' : '05:10',
      );
      // first log belongs to the night of 11-15: target 22:30+120min = 00:30 on 11-16 → +10
      expect(r.nights[0].nightDate, '2026-11-15');
      expect(r.nights[0].bedtimeDevMin, 10);
      expect(r.nights[0].wakeDevMin, 5); // fajr 05:10 - 15 = 04:55 → 05:00 is +5
      // second: night 11-16, target 22:30+120 = 00:30 on 11-17 → 23:50 is -40 (not met, tolerance 30)
      expect(r.nights[1].bedtimeDevMin, -40);
      expect(r.nights[1].bedtimeMet, false);
    });

    test('أوقات الصلاة غير متاحة لتاريخ: يرجع للهدف الثابت إن وُجد وإلا لا انحراف', () {
      final fixedToo = UserSettings(
        id: 's', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
        bedtimePrayer: PrayerName.isha, bedtimeOffsetMin: 90, targetBedtime: '22:30',
      );
      final logs = [_log(0, {'sleep_start': '2026-11-15T22:40', 'sleep_end': '2026-11-16T05:20'})];
      expect(sleepAdherence(fixedToo, logs, prayer: (iso, p) => null).nights.first.bedtimeDevMin, 10);
      final anchoredOnly = UserSettings(
        id: 's', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
        bedtimePrayer: PrayerName.isha, bedtimeOffsetMin: 90,
      );
      final r = sleepAdherence(anchoredOnly, logs);
      expect(r.nights.first.bedtimeDevMin, isNull);
      expect(r.trackedNights, 1);
    });

    test('hasBedtimeTarget/hasWakeTarget: الهدف المربوط يُحسب هدفاً', () {
      final s = UserSettings(id: 's', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026), bedtimePrayer: PrayerName.isha);
      expect(hasBedtimeTarget(s), isTrue);
      expect(hasWakeTarget(s), isFalse);
    });
  });
}
