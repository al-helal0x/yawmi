// OWNER: Member 4. Pure logic around prayer times and reminder planning.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/core/notifications/notification_ids.dart';
import 'package:yawmi/core/prayer/prayer_logic.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';
import 'package:yawmi/features/schedule/engine/resolve_routines.dart';

PrayerDay _day(String date) => PrayerDay.fromJson({
      'id': 'p-$date',
      'created_at': '2026-01-01T00:00:00Z',
      'updated_at': '2026-01-01T00:00:00Z',
      'date': date,
      'latitude': 48.58,
      'longitude': 7.75,
      'method': 3,
      'fajr': '05:10',
      'sunrise': '06:30',
      'dhuhr': '11:40',
      'asr': '14:30',
      'maghrib': '16:55',
      'isha': '18:20',
    });

void main() {
  group('normalizeHhmm', () {
    test('strips the timezone suffix and pads', () {
      expect(normalizeHhmm('05:10 (CET)'), '05:10');
      expect(normalizeHhmm('5:07'), '05:07');
      expect(normalizeHhmm('18:20 (+03)'), '18:20');
    });
    test('rejects garbage', () {
      expect(normalizeHhmm(null), isNull);
      expect(normalizeHhmm('soon'), isNull);
      expect(normalizeHhmm('25:00'), isNull);
    });
  });

  group('Aladhan', () {
    test('date format', () => expect(aladhanDate('2026-11-15'), '15-11-2026'));

    test('parses data.timings', () {
      final d = prayerDayFromAladhan({
        'data': {
          'timings': {'Fajr': '05:10 (CET)', 'Sunrise': '06:30 (CET)', 'Dhuhr': '11:40', 'Asr': '14:30', 'Maghrib': '16:55', 'Isha': '18:20', 'Imsak': '05:00'}
        }
      }, date: '2026-11-15', latitude: 48.58, longitude: 7.75, method: 3)!;
      expect(d.fajr, '05:10');
      expect(d.isha, '18:20');
      expect(d.date, '2026-11-15');
    });

    test('missing time => null (caller falls back)', () {
      expect(prayerDayFromAladhan({'data': {'timings': {'Fajr': '05:10'}}}, date: '2026-11-15', latitude: 0, longitude: 0, method: 3), isNull);
      expect(prayerDayFromAladhan({'oops': 1}, date: '2026-11-15', latitude: 0, longitude: 0, method: 3), isNull);
    });
  });

  group('cache + fallback', () {
    test('cache matches only same date/method and nearby coordinates (< 0.05°)', () {
      final d = _day('2026-11-15');
      bool m({String date = '2026-11-15', int method = 3, double lat = 48.58, double lng = 7.75}) =>
          prayerCacheMatches(d, date: date, method: method, latitude: lat, longitude: lng);
      expect(m(), true);
      expect(m(lat: 48.62), true);
      expect(m(lat: 48.70), false);
      expect(m(method: 4), false);
      expect(m(date: '2026-11-16'), false);
    });

    test('fallback day is recognisable and complete', () {
      final f = fallbackPrayerDay('2026-11-15');
      expect(isFallbackPrayer(f), true);
      expect(isFallbackPrayer(_day('2026-11-15')), false);
      expect(f.fajr, '05:10');
    });
  });

  group('nextPrayer', () {
    final today = _day('2026-11-15');
    final tomorrow = _day('2026-11-16');
    test('before Fajr -> Fajr', () => expect(nextPrayer(today, DateTime(2026, 11, 15, 4), tomorrow: tomorrow)!.name, PrayerName.fajr));
    test('after Fajr, sunrise is skipped -> Dhuhr', () => expect(nextPrayer(today, DateTime(2026, 11, 15, 6), tomorrow: tomorrow)!.name, PrayerName.dhuhr));
    test('between Asr and Maghrib', () => expect(nextPrayer(today, DateTime(2026, 11, 15, 15), tomorrow: tomorrow)!.name, PrayerName.maghrib));
    test('after Isha -> tomorrow Fajr', () {
      final n = nextPrayer(today, DateTime(2026, 11, 15, 22), tomorrow: tomorrow)!;
      expect(n.name, PrayerName.fajr);
      expect(n.at, DateTime(2026, 11, 16, 5, 10));
    });
    test('after Isha without tomorrow -> null', () => expect(nextPrayer(today, DateTime(2026, 11, 15, 22)), isNull));
    test('exactly at the adhan the NEXT one is returned', () => expect(nextPrayer(today, DateTime(2026, 11, 15, 11, 40), tomorrow: tomorrow)!.name, PrayerName.asr));
  });

  group('notification ids', () {
    test('stable, positive, 31-bit', () {
      final a = notificationIdFor('prayer:2026-11-15:fajr');
      expect(a, notificationIdFor('prayer:2026-11-15:fajr'));
      expect(a >= 0 && a <= 0x7fffffff, true);
      expect(a == notificationIdFor('prayer:2026-11-15:dhuhr'), false);
    });
  });

  group('reminder planning', () {
    test('prayer reminders: only future ones, sorted, 5 per day', () {
      final now = DateTime(2026, 11, 15, 12);
      final r = planPrayerReminders([_day('2026-11-15'), _day('2026-11-16')], now);
      expect(r.length, 3 + 5); // asr, maghrib, isha today + 5 tomorrow
      expect(r.first.id, 'prayer:2026-11-15:asr');
      for (var i = 1; i < r.length; i++) {
        expect(r[i].at.isBefore(r[i - 1].at), false);
      }
      expect(r.first.title, 'حان وقت صلاة العصر');
    });

    test('lead time shifts the reminder and changes the title', () {
      final r = planPrayerReminders([_day('2026-11-15')], DateTime(2026, 11, 15, 12), leadMin: 10);
      expect(r.first.at, DateTime(2026, 11, 15, 14, 20));
      expect(r.first.title, 'صلاة العصر بعد 10 دقيقة');
    });

    test('block reminders: only university/course/work, only if the lead time is still ahead', () {
      DateTime t(int h, int m) => DateTime(2026, 11, 15, h, m);
      final blocks = [
        ResolvedBlock(title: 'جامعة', kind: BlockKind.university, start: t(8, 0), end: t(10, 0), routineId: 'r1'),
        ResolvedBlock(title: 'قهوة', kind: BlockKind.other, start: t(9, 0), end: t(9, 10), routineId: 'r2'),
        ResolvedBlock(title: 'كورس', kind: BlockKind.course, start: t(12, 10), end: t(13, 0), routineId: 'r3'),
      ];
      final r = planBlockReminders(blocks, t(7, 45)); // 08:00 - 30 = 07:30 already passed
      expect(r.length, 1);
      expect(r.single.title, 'استعد: كورس');
      expect(r.single.at, t(11, 40));
    });
  });
  group('phase 2 reminders', () {
    UserSettings st(String? bed) => UserSettings.fromJson({'id': 's', 'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-01-01T00:00:00Z', 'target_bedtime': bed});

    test('bedtime reminder: 30 min before, today only if still ahead, 7 nights', () {
      final r = planBedtimeReminders(st('23:00'), DateTime(2026, 11, 15, 22, 45)); // 22:30 already passed
      expect(r.length, 6);
      expect(r.first.id, 'bedtime:2026-11-16');
      expect(r.first.at, DateTime(2026, 11, 16, 22, 30));
      expect(r.first.title, 'اقترب موعد النوم');
      final all = planBedtimeReminders(st('23:00'), DateTime(2026, 11, 15, 8));
      expect(all.length, 7);
      expect(all.first.at, DateTime(2026, 11, 15, 22, 30));
    });

    test('bedtime after midnight belongs to the night of the previous day', () {
      final r = planBedtimeReminders(st('00:30'), DateTime(2026, 11, 15, 8));
      expect(r.first.at, DateTime(2026, 11, 16, 0, 0));
      expect(r.first.id, 'bedtime:2026-11-15');
    });

    test('no target (or invalid) => nothing', () {
      expect(planBedtimeReminders(st(null), DateTime(2026, 11, 15)), isEmpty);
      expect(planBedtimeReminders(st('25:99'), DateTime(2026, 11, 15)), isEmpty);
    });

    test('class reminders follow the RESOLVED (prayer-anchored) time of an event', () {
      final p = _day('2026-11-15');
      final ev = CalEvent.fromJson({
        'id': 'e1', 'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-01-01T00:00:00Z',
        'title': 'مراجعة', 'kind': 'course',
        'starts_at': DateTime(2026, 11, 15, 10).toUtc().toIso8601String(),
        'ends_at': DateTime(2026, 11, 15, 10, 30).toUtc().toIso8601String(),
        'anchor_prayer': 'maghrib', 'anchor_offset_min': -30,
      });
      final blocks = resolveDay(DateTime(2026, 11, 15), const [], [ev], p, st(null));
      final r = planBlockReminders(blocks, DateTime(2026, 11, 15, 9));
      expect(r.single.at, DateTime(2026, 11, 15, 15, 55)); // 16:25 - 30 min
    });
  });
  group('phase 3 — bedtime reminder with a prayer-anchored target', () {
    UserSettings st(Map<String, dynamic> j) => UserSettings.fromJson({'id': 's', 'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-01-01T00:00:00Z', ...j});
    final anchored = st({'bedtime_prayer': 'isha', 'bedtime_offset_min': 90});

    test('isha 18:20 + 90 = 19:50 => reminder 19:20, one per night, each night with its own prayer times', () {
      final days = {
        '2026-11-15': _day('2026-11-15'),
        '2026-11-16': PrayerDay.fromJson({..._day('2026-11-16').toJson(), 'isha': '18:19'}),
      };
      final r = planBedtimeReminders(anchored, DateTime(2026, 11, 15, 8), days: 2, prayerFor: (d) => days['${d.year}-${d.month}-${d.day}'.replaceAllMapped(RegExp(r'-(\d)(?!\d)'), (m) => '-0${m[1]}')]);
      expect(r.length, 2);
      expect(r[0].at, DateTime(2026, 11, 15, 19, 20));
      expect(r[1].at, DateTime(2026, 11, 16, 19, 19)); // 18:19 + 90 - 30
      expect(r[0].id, 'bedtime:2026-11-15');
    });

    test('a negative offset moves it before the prayer; nights without real prayer times are skipped', () {
      final s = st({'bedtime_prayer': 'maghrib', 'bedtime_offset_min': -10});
      final r = planBedtimeReminders(s, DateTime(2026, 11, 15, 8), days: 2, prayerFor: (d) => d.day == 15 ? _day('2026-11-15') : null);
      expect(r.length, 1);
      expect(r.single.at, DateTime(2026, 11, 15, 16, 15)); // 16:55 - 10 - 30
      final fallbackOnly = planBedtimeReminders(anchored, DateTime(2026, 11, 15, 8), days: 1, prayerFor: (d) => fallbackPrayerDay('2026-11-15'));
      expect(fallbackOnly, isEmpty);
    });

    test('anchored wins over the fixed target; fixed behaviour is unchanged', () {
      final both = st({'bedtime_prayer': 'isha', 'bedtime_offset_min': 90, 'target_bedtime': '23:00'});
      final r = planBedtimeReminders(both, DateTime(2026, 11, 15, 8), days: 1, prayerFor: (d) => _day('2026-11-15'));
      expect(r.single.at, DateTime(2026, 11, 15, 19, 20));
      final fixed = planBedtimeReminders(st({'target_bedtime': '23:00'}), DateTime(2026, 11, 15, 8), days: 1);
      expect(fixed.single.at, DateTime(2026, 11, 15, 22, 30));
    });
  });
}
