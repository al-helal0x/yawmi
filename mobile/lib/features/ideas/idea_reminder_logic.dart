// OWNER: Member 5. Pure helpers for prayer-linked idea reminders (no plugin imports => unit-testable).
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/time_utils.dart';

String prayerClock(PrayerDay day, PrayerName p) {
  switch (p) {
    case PrayerName.fajr:
      return day.fajr;
    case PrayerName.sunrise:
      return day.sunrise;
    case PrayerName.dhuhr:
      return day.dhuhr;
    case PrayerName.asr:
      return day.asr;
    case PrayerName.maghrib:
      return day.maghrib;
    case PrayerName.isha:
      return day.isha;
  }
}

/// The instant of "[prayer] ± [offsetMin]" on [dateIso], using that day's prayer times; null if the date/time is malformed.
DateTime? ideaPrayerReminderAt({required PrayerName prayer, required int offsetMin, required String dateIso, required PrayerDay day}) {
  try {
    return hhmmOn(dateIso, prayerClock(day, prayer)).add(Duration(minutes: offsetMin));
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}

/// Arabic label such as «الفجر − 15» / «المغرب + 30» / «العشاء».
String prayerReminderLabel(PrayerName p, int offsetMin) {
  if (offsetMin == 0) return p.labelAr;
  return '${p.labelAr} ${offsetMin > 0 ? '+' : '−'} ${offsetMin.abs()}';
}
