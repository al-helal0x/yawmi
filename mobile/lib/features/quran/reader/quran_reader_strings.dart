// OWNER: Member 5. Wording of the mushaf reader (/quran/read). Neutral. No Quran text.
class QuranReaderStrings {
  QuranReaderStrings._();

  static const title = 'المصحف';
  static const surahsTab = 'السور';
  static const juzTab = 'الأجزاء';
  static const index = 'الفهرس';
  static const goToPage = 'انتقال إلى صفحة';
  static const pageField = 'رقم الصفحة (1 إلى 604)';
  static const pageInvalid = 'أدخل رقماً من 1 إلى 604';
  static const go = 'انتقال';
  static const cancel = 'إلغاء';
  static const resume = 'تابع من حيث وقفت';
  static const previousPage = 'الصفحة السابقة';
  static const nextPage = 'الصفحة التالية';
  static const bigger = 'تكبير الخط';
  static const smaller = 'تصغير الخط';
  static const darkMode = 'الوضع الداكن';
  static const lightMode = 'الوضع الفاتح';
  static const textUnavailable = 'تعذّر عرض النص الآن';
  static const retry = 'إعادة المحاولة';

  static const about = 'عن النص';
  static const sourceName = 'المصدر: مشروع Tanzil، النص العثماني (رواية حفص)، برخصة CC BY 3.0';
  static const sourceLink = 'https://tanzil.net';
  static const copyLink = 'نسخ الرابط';
  static const copied = 'نُسخ الرابط';
  static const noticeTitle = 'الإشعار الوارد في الملف';

  static String page(int n) => 'صفحة $n';
  static String juz(int n) => 'الجزء $n';
  static String juzRange(int a, int b) => a == b ? juz(a) : 'الجزءان $a–$b';
  static String surah(String name) => 'سورة $name';
}
