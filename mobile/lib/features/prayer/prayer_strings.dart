// OWNER: Member 4. Arabic strings for prayer times.
class PrayerStrings {
  PrayerStrings._();
  static const title = 'مواقيت الصلاة';
  static const next = 'الصلاة القادمة';
  static const approximate = 'أوقات تقريبية — تعذّر الجلب، سيُحدَّث عند توفر الاتصال';
  static const unavailable = 'تعذّر جلب مواقيت اليوم';
  static const loading = 'جارٍ تحميل المواقيت…';
  static String inTime(String name, String left) => '$name بعد $left';
  static String hoursMinutes(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m د';
    if (m == 0) return '$h س';
    return '$h س $m د';
  }
}
