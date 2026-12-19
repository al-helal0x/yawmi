// OWNER: Member 4. Round D prayer rule (contract §3): start = max(adhan, jama - (prep + walk)). Nothing before the adhan.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/engine/compute_gaps.dart';
import 'package:yawmi/features/schedule/engine/ledger.dart';
import 'package:yawmi/features/schedule/engine/prayer_blocks.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/shared/phase4.dart';

const _stamp = '2026-11-01T00:00:00Z';
const _times = {'fajr': '05:10', 'sunrise': '06:30', 'dhuhr': '11:40', 'asr': '14:30', 'maghrib': '16:55', 'isha': '18:20'};

String _hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

UserSettings _settings(Object? ps) => UserSettings.fromJson({
      'id': 's',
      'created_at': _stamp,
      'updated_at': _stamp,
      'trip_margin_min': 15,
      'safety_margin_pct': 10,
      'target_bedtime': '22:30',
      'wake_prayer': 'fajr',
      'wake_offset_min': 0,
      'prayer_settings': ps,
    });

PrayerDay _day() => PrayerDay.fromJson({'id': 'p', 'created_at': _stamp, 'updated_at': _stamp, 'date': '2026-11-17', 'latitude': 0, 'longitude': 0, 'method': 3, ..._times});

PrayerBlocksResult _blocks(Object? ps) {
  final date = DateTime(2026, 11, 17); // a Tuesday
  final settings = _settings(ps);
  final prayer = _day();
  final w = dayBounds(date, prayer, settings);
  return computePrayerBlocks(date: date, prayer: prayer, explicit: const [], windowStart: w.start, windowEnd: w.end, prayerSettings: settings.prayerSettings);
}

GeneratedPrayer _of(PrayerBlocksResult r, String p) => r.generated.firstWhere((g) => g.prayer == p);

void main() {
  test('defaults: maghrib and isha start exactly at the adhan (10 < prep + walk = 13)', () {
    final r = _blocks(<String, dynamic>{});
    final maghrib = _of(r, 'maghrib');
    expect([_hm(maghrib.start), _hm(maghrib.jama), _hm(maghrib.end)], ['16:55', '17:05', '17:25']);
    final isha = _of(r, 'isha');
    expect([_hm(isha.start), _hm(isha.jama), _hm(isha.end)], ['18:20', '18:30', '18:50']);
    expect(maghrib.visible.single.start, maghrib.start);
  });

  test('defaults: fajr, dhuhr and asr keep prep + walk before the congregation (20 > 13)', () {
    final r = _blocks(<String, dynamic>{});
    expect([for (final p in ['fajr', 'dhuhr', 'asr']) _hm(_of(r, p).start)], ['05:17', '11:47', '14:37']);
    expect([for (final p in ['fajr', 'dhuhr', 'asr']) _hm(_of(r, p).jama)], ['05:30', '12:00', '14:50']);
  });

  test('the boundary: offset 14 -> adhan + 1, offset 13 -> exactly the adhan, offset 12 -> clamped to the adhan', () {
    String startFor(int offset) => _hm(_of(_blocks({'iqama_offset_min': {'maghrib': offset}}), 'maghrib').start);
    expect(startFor(14), '16:56');
    expect(startFor(13), '16:55');
    expect(startFor(12), '16:55');
    expect(startFor(0), '16:55'); // an immediate congregation: still nothing before the adhan
  });

  test('the clamp moves only the start: the end still follows the congregation', () {
    final g = _of(_blocks({'iqama_offset_min': {'isha': 0}}), 'isha');
    expect([_hm(g.start), _hm(g.jama), _hm(g.end)], ['18:20', '18:20', '18:40']);
  });

  test('the minutes between the adhan and the start stay free (not owned by the prayer)', () {
    final r = _blocks(<String, dynamic>{});
    final fajr = _of(r, 'fajr');
    expect(fajr.visible.single.start.isAfter(DateTime(2026, 11, 17, 5, 10)), true);
    final date = DateTime(2026, 11, 17);
    final settings = _settings(<String, dynamic>{});
    final prayer = _day();
    final w = dayBounds(date, prayer, settings);
    final blocks = resolveDay(date, const [], const [], prayer, settings);
    final ledger = computeLedger(blocks, w.start, w.end, tripMarginMin: 15, safetyMarginPct: 10);
    // 33 + 33 + 33 + 30 + 30 minutes: the old rule would have deducted 10 more at maghrib and 10 at isha
    expect(ledger.accounts['prayer'], 159);
    expect(ledger.balanced, true);
  });

  test('Friday dhuhr uses jumuah and is clamped the same way', () {
    final date = DateTime(2026, 11, 20); // a Friday
    final settings = _settings({
      'jumuah': {'iqama_offset_min': 5}
    });
    final prayer = PrayerDay.fromJson({'id': 'p', 'created_at': _stamp, 'updated_at': _stamp, 'date': '2026-11-20', 'latitude': 0, 'longitude': 0, 'method': 3, ..._times});
    final w = dayBounds(date, prayer, settings);
    final r = computePrayerBlocks(date: date, prayer: prayer, explicit: const [], windowStart: w.start, windowEnd: w.end, prayerSettings: settings.prayerSettings);
    final g = _of(r, 'dhuhr');
    expect([_hm(g.start), _hm(g.jama)], ['11:40', '11:45']); // jama - (10 + 8) is before the adhan
  });

  test('an explicit block that starts at the adhan still wins over the clamped generated block', () {
    final date = DateTime(2026, 11, 17);
    final settings = _settings(<String, dynamic>{});
    final prayer = _day();
    final w = dayBounds(date, prayer, settings);
    final explicit = [ResolvedBlock(title: 'موعد', kind: BlockKind.other, start: DateTime(date.year, date.month, date.day, 16, 55), end: DateTime(date.year, date.month, date.day, 17, 0))];
    final r = computePrayerBlocks(date: date, prayer: prayer, explicit: explicit, windowStart: w.start, windowEnd: w.end, prayerSettings: settings.prayerSettings);
    final g = _of(r, 'maghrib');
    expect(g.overlap, true);
    expect([_hm(g.visible.single.start), _hm(g.visible.single.end)], ['17:00', '17:25']);
  });

  test('kMinGapMin stays the shared minimum gap', () => expect(kMinGapMin, 15));
}
