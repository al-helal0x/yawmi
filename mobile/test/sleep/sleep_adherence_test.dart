// OWNER: Member 5. Runs contracts/test_vectors/sleep_adherence.json (shared with the web).
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/sleep/sleep_adherence.dart';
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
}
