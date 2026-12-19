// OWNER: Member 5. loadPrayerLookup: days are fetched together and a day that fails or does not answer is just unknown.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/sleep/prayer_lookup.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

PrayerDay _day(String iso) => PrayerDay.fromJson({
      'id': 'p-$iso', 'created_at': '2026-11-01T00:00:00Z', 'updated_at': '2026-11-01T00:00:00Z',
      'date': iso, 'latitude': 0, 'longitude': 0, 'method': 3,
      'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20',
    });

void main() {
  test('غير مطلوب: لا جلب ولا قيم', () async {
    var calls = 0;
    final l = await loadPrayerLookup(
        needed: false, from: DateTime(2026, 11, 1), to: DateTime(2026, 11, 3), fetch: (iso) async {
      calls++;
      return _day(iso);
    });
    expect(calls, 0);
    expect(l('2026-11-01', PrayerName.fajr), isNull);
  });

  test('اليوم الفاشل مجهول والبقية تُقرأ', () async {
    final l = await loadPrayerLookup(
        needed: true, from: DateTime(2026, 11, 1), to: DateTime(2026, 11, 3), fetch: (iso) async {
      if (iso == '2026-11-02') throw StateError('x');
      return _day(iso);
    });
    expect(l('2026-11-01', PrayerName.fajr), '05:10');
    expect(l('2026-11-02', PrayerName.fajr), isNull);
    expect(l('2026-11-03', PrayerName.isha), '18:20');
  });

  test('اليوم الذي لا يرد يُترك بعد المهلة ولا يعلّق الباقي', () async {
    final l = await loadPrayerLookup(
      needed: true,
      from: DateTime(2026, 11, 1),
      to: DateTime(2026, 11, 2),
      dayTimeout: const Duration(milliseconds: 50),
      fetch: (iso) => iso == '2026-11-01' ? Completer<PrayerDay>().future : Future.value(_day(iso)),
    );
    expect(l('2026-11-01', PrayerName.fajr), isNull);
    expect(l('2026-11-02', PrayerName.fajr), '05:10');
  });
}
