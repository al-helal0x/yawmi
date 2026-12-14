// OWNER: Member 4. Arabic strings of the now-and-next card (contracts/phase4_prayer.md §8.1).
class SchedulePrayerStrings {
  SchedulePrayerStrings._();

  // line 1: one text per `current.type` (an event shows its own title)
  static const prayer = 'الصلاة';
  static const gap = 'وقت فراغ';
  static const commute = 'في الطريق';
  static const margin = 'هامش';
  static const sleep = 'وقت النوم';
  static const beforeWindow = 'قبل بداية اليوم';
  static const afterWindow = 'بعد نهاية اليوم';

  /// Line 2: the next block and the time left (already formatted).
  static String next(String title, String left) => 'التالي: $title بعد $left';

  /// Line 3: the free time and its usable part (already formatted).
  static String available(String minutes, String usable) => 'الوقت المتاح: $minutes، الصالح منه: $usable';
}
