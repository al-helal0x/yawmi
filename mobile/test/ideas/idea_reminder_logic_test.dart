// OWNER: Member 5
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/ideas/idea_reminder_logic.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

PrayerDay day(String date, {String fajr = '05:12', String maghrib = '17:40', String isha = '19:05'}) => PrayerDay(
    id: 'p', userId: '', createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
    date: date, latitude: 24, longitude: 46, method: 3,
    fajr: fajr, sunrise: '06:30', dhuhr: '11:45', asr: '14:50', maghrib: maghrib, isha: isha);

void main() {
  test('الفجر − 15 يعطي 04:57 في اليوم نفسه', () {
    final at = ideaPrayerReminderAt(prayer: PrayerName.fajr, offsetMin: -15, dateIso: '2026-11-15', day: day('2026-11-15'));
    expect(at, DateTime(2026, 11, 15, 4, 57));
  });

  test('المغرب + 30 والعشاء بلا إزاحة', () {
    expect(ideaPrayerReminderAt(prayer: PrayerName.maghrib, offsetMin: 30, dateIso: '2026-11-15', day: day('2026-11-15')),
        DateTime(2026, 11, 15, 18, 10));
    expect(ideaPrayerReminderAt(prayer: PrayerName.isha, offsetMin: 0, dateIso: '2026-11-15', day: day('2026-11-15')),
        DateTime(2026, 11, 15, 19, 5));
  });

  test('الإزاحة تعبر منتصف الليل', () {
    expect(ideaPrayerReminderAt(prayer: PrayerName.isha, offsetMin: 180, dateIso: '2026-11-15', day: day('2026-11-15')),
        DateTime(2026, 11, 15, 22, 5));
    expect(ideaPrayerReminderAt(prayer: PrayerName.fajr, offsetMin: -300, dateIso: '2026-11-15', day: day('2026-11-15')),
        DateTime(2026, 11, 15, 0, 12));
  });

  test('تتحرك مع تغيّر أوقات الصلاة (نفس الفكرة، يوم مختلف)', () {
    final a = ideaPrayerReminderAt(prayer: PrayerName.fajr, offsetMin: 15, dateIso: '2026-11-15', day: day('2026-11-15', fajr: '05:12'));
    final b = ideaPrayerReminderAt(prayer: PrayerName.fajr, offsetMin: 15, dateIso: '2026-11-16', day: day('2026-11-16', fajr: '05:13'));
    expect(a, DateTime(2026, 11, 15, 5, 27));
    expect(b, DateTime(2026, 11, 16, 5, 28));
  });

  test('تاريخ أو وقت تالف → null بدل استثناء', () {
    expect(ideaPrayerReminderAt(prayer: PrayerName.fajr, offsetMin: 0, dateIso: 'غلط', day: day('x')), isNull);
    expect(ideaPrayerReminderAt(prayer: PrayerName.fajr, offsetMin: 0, dateIso: '2026-11-15', day: day('x', fajr: '--')), isNull);
  });

  test('التسمية: بدون إزاحة وبها', () {
    expect(prayerReminderLabel(PrayerName.fajr, 0), 'الفجر');
    expect(prayerReminderLabel(PrayerName.fajr, 15), 'الفجر + 15');
    expect(prayerReminderLabel(PrayerName.maghrib, -30), 'المغرب − 30');
  });
}
