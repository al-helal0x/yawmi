// OWNER: Member 4. No silent fallback to Aladhan (contracts/phase4_field.md §7): the Edge Function fails with and without
// a cached row of the day.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/prayer/prayer_load_logic.dart';
import 'package:yawmi/shared/models/models.dart';

PrayerDay _day(String id) => PrayerDay.fromJson({
      'id': id,
      'created_at': '2026-11-01T00:00:00Z',
      'updated_at': '2026-11-01T00:00:00Z',
      'date': '2026-11-17',
      'latitude': 0,
      'longitude': 0,
      'method': 3,
      'fajr': '05:10',
      'sunrise': '06:30',
      'dhuhr': '11:40',
      'asr': '14:30',
      'maghrib': '16:55',
      'isha': '18:20',
    });

class _Calls {
  int cached = 0, edge = 0, sameDate = 0, direct = 0;
}

Future<PrayerLoad> _run(
  _Calls c, {
  PrayerDay? cached,
  PrayerDay? edge,
  bool edgeThrows = false,
  PrayerDay? sameDate,
  PrayerDay? direct,
  bool withDirect = false,
}) =>
    resolvePrayerDay(
      cached: () async {
        c.cached++;
        return cached;
      },
      edge: () async {
        c.edge++;
        if (edgeThrows) throw StateError('function failed');
        return edge;
      },
      sameDate: () async {
        c.sameDate++;
        return sameDate;
      },
      direct: withDirect
          ? () async {
              c.direct++;
              return direct;
            }
          : null,
    );

void main() {
  test('a cached row that matches is used and nothing is fetched', () async {
    final c = _Calls();
    final r = await _run(c, cached: _day('c'), edge: _day('e'));
    expect([r.day!.id, r.source, c.edge], ['c', PrayerSource.cache, 0]);
  });

  test('the function answers: its row is used', () async {
    final c = _Calls();
    final r = await _run(c, edge: _day('e'));
    expect([r.day!.id, r.source], ['e', PrayerSource.edge]);
  });

  test('the function FAILS and the day is cached: the cached row of the same date is used, no third party', () async {
    final c = _Calls();
    final r = await _run(c, edgeThrows: true, sameDate: _day('old'), direct: _day('aladhan'));
    expect([r.day!.id, r.source, c.direct], ['old', PrayerSource.sameDateCache, 0]);
  });

  test('the function returns nothing and the day is cached: same', () async {
    final c = _Calls();
    final r = await _run(c, sameDate: _day('old'));
    expect(r.source, PrayerSource.sameDateCache);
  });

  test('the function FAILS and nothing is cached: NO times (no prayer blocks, a neutral note), and no direct call', () async {
    final c = _Calls();
    final r = await _run(c, edgeThrows: true);
    expect([r.day, r.source, r.unavailable, c.direct], [null, PrayerSource.none, true, 0]);
  });

  test('a real build passes no direct source: the other sources are all that is asked', () async {
    final c = _Calls();
    await _run(c, edgeThrows: true);
    expect([c.cached, c.edge, c.sameDate, c.direct], [1, 1, 1, 0]);
  });

  test('the Demo (no backend) may use the direct source, only after everything else came up empty', () async {
    final c = _Calls();
    final r = await _run(c, edgeThrows: true, direct: _day('aladhan'), withDirect: true);
    expect([r.day!.id, r.source], ['aladhan', PrayerSource.direct]);
    final c2 = _Calls();
    await _run(c2, sameDate: _day('old'), direct: _day('aladhan'), withDirect: true);
    expect(c2.direct, 0);
  });

  test('a source that throws is only an empty source (never an exception to the caller)', () async {
    final r = await resolvePrayerDay(
      cached: () async => throw StateError('db'),
      edge: () async => throw StateError('net'),
      sameDate: () async => throw StateError('db'),
    );
    expect(r.unavailable, true);
  });
}
