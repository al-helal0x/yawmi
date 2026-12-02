// OWNER: Member 5
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/sleep/sleep_logic.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

DateTime d(int day, int h, [int m = 0]) => DateTime(2026, 11, day, h, m);
SleepLog log(DateTime s, DateTime e, {SleepSource src = SleepSource.watch}) => SleepLog(
    id: '${s.millisecondsSinceEpoch}', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
    sleepStart: s.toUtc(), sleepEnd: e.toUtc(), source: src);

void main() {
  group('mergeSessions', () {
    test('يدمج مقاطع الليلة الواحدة', () {
      final r = mergeSessions([
        SleepSession(d(14, 23), d(15, 2)),
        SleepSession(d(15, 2, 20), d(15, 6)),
      ]);
      expect(r.length, 1);
      expect(r.first.start, d(14, 23));
      expect(r.first.end, d(15, 6));
    });
    test('فجوة كبيرة = ليلتان، وقيلولة قصيرة جداً تُهمل', () {
      final r = mergeSessions([
        SleepSession(d(14, 23), d(15, 6)),
        SleepSession(d(15, 14), d(15, 14, 10)),
        SleepSession(d(15, 23), d(16, 6)),
      ]);
      expect(r.length, 2);
    });
    test('مقطع غير صالح (النهاية قبل البداية) يُهمل', () {
      expect(mergeSessions([SleepSession(d(15, 6), d(15, 5))]), isEmpty);
    });
  });

  group('planSleepSync (بدون تكرار)', () {
    final s = SleepSession(d(14, 23), d(15, 6));
    test('ليلة جديدة تُنشأ', () {
      final p = planSleepSync([], [s]);
      expect(p.create.length, 1);
      expect(p.update.length, 0);
    });
    test('نفس sleep_start لا يُكرَّر ولا يُحدَّث إن لم تتغير النهاية', () {
      final p = planSleepSync([log(d(14, 23), d(15, 6))], [s]);
      expect(p.create.length, 0);
      expect(p.update.length, 0);
    });
    test('تغيّرت نهاية الليلة → تحديث', () {
      final p = planSleepSync([log(d(14, 23), d(15, 5))], [s]);
      expect(p.create.length, 0);
      expect(p.update.length, 1);
    });
    test('سجل يدوي يغطي الليلة → لا نسخة مكررة من الساعة', () {
      final p = planSleepSync([log(d(14, 23, 30), d(15, 6), src: SleepSource.manual)], [s]);
      expect(p.create.length, 0);
    });
    test('تشغيل المزامنة مرتين لا ينتج تكراراً', () {
      final first = planSleepSync([], [s]);
      final existing = [log(first.create.first.start, first.create.first.end)];
      final second = planSleepSync(existing, [s]);
      expect(second.create.length + second.update.length, 0);
    });
  });

  group('إحصاءات', () {
    test('lastNights يملأ 14 يوماً ويجمع حسب يوم الاستيقاظ', () {
      final r = lastNights([log(d(14, 23), d(15, 6)), log(d(15, 14), d(15, 15))], today: d(16, 12));
      expect(r.length, 14);
      expect(r.last.minutes, 0);
      final nov15 = r.firstWhere((n) => n.date.day == 15);
      expect(nov15.minutes, 7 * 60 + 60);
    });
    test('lastNight آخر استيقاظ', () {
      expect(lastNight([log(d(13, 23), d(14, 6)), log(d(14, 23), d(15, 6))])!.sleepEnd, d(15, 6).toUtc());
      expect(lastNight([]), isNull);
    });
    test('minutesAfterFajr: بعد/قبل الفجر', () {
      expect(minutesAfterFajr(log(d(14, 23), d(15, 6)), '05:00'), 60);
      expect(minutesAfterFajr(log(d(14, 23), d(15, 4, 30)), '05:00'), -30);
    });
    test('formatDuration', () {
      expect(formatDuration(450), '7 س 30 د');
      expect(formatDuration(60), '1 س');
      expect(formatDuration(25), '25 د');
    });
  });
}
