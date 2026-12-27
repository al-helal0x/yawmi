// OWNER: Member 5. Wording of the mushaf reader (/quran/read). Neutral. No Quran text.
import 'mushaf_pages.dart' show arabicDigits;

class QuranReaderStrings {
  QuranReaderStrings._();

  static const title = 'المصحف';
  static const surahsTab = 'السور';
  static const juzTab = 'الأجزاء';
  static const index = 'الفهرس';
  static const resume = 'تابع من حيث توقفت';
  static const resumeButton = 'تابع القراءة';
  static const marksTab = 'علاماتي';
  static const searchHint = 'ابحث عن سورة أو رقم صفحة';
  static const noResults = 'لا توجد نتائج';
  static const noMarks = 'لا علامات بعد. تُضاف من زر «علامة» أثناء القراءة.';
  static const addMark = 'ضع علامة';
  static const removeMark = 'أزل العلامة';
  static const deleteMark = 'حذف العلامة';
  static String goToPageNumber(int n) => 'انتقل إلى صفحة ${arabicDigits(n)}';
  static String shortPage(int n) => 'ص ${arabicDigits(n)}';
  static String juzArabic(int n) => 'الجزء ${arabicDigits(n)}';
  static String markTitle(String name, int ayah) => 'سورة $name · الآية ${arabicDigits(ayah)}';
  static const bigger = 'تكبير الخط';
  static const smaller = 'تصغير الخط';
  static const textUnavailable = 'تعذّر عرض النص الآن';
  static const retry = 'إعادة المحاولة';

  static const about = 'عن النص';
  static const sourceName = 'المصدر: مشروع Tanzil، النص العثماني (رواية حفص)، برخصة CC BY 3.0';
  static const sourceLink = 'https://tanzil.net';
  static const copyLink = 'نسخ الرابط';
  static const copied = 'نُسخ الرابط';
  static const noticeTitle = 'الإشعار الوارد في الملف';

  static String juz(int n) => 'الجزء $n';
  static String juzRange(int a, int b) => a == b ? juz(a) : 'الجزءان $a–$b';
  static String surah(String name) => 'سورة $name';

  static const back = 'رجوع';
  static const bookmark = 'علامة';
  static const recitePage = 'سمّع هذه الصفحة';
  static const fontDown = 'أ−';
  static const fontUp = 'أ+';
  static const themeLight = 'فاتح';
  static const themePaper = 'ورقي';
  static const themeNight = 'ليلي';
  static String pageArabic(int n) => 'صفحة ${arabicDigits(n)}';
  static String ofPages(int n) => 'من ${arabicDigits(n)}';

  static const markHere = 'ضع علامة هنا';
  static const reciteFrom = 'سمّع من هذه الآية';
  static const copyAyah = 'انسخ الآية';
  static const ayahCopied = 'نُسخت الآية';
  static const tapToReveal = 'المس للكشف';
  static const showAyah = 'أظهر الآية';
  static const reciteDone = 'أنهيت';
  static const hiddenWord = 'كلمة مخفية';
  static const reciteAllShown = 'وضع التسميع · ظهرت الآيات كلها';
  static String reciteTitle(int ayah, int count) =>
      'وضع التسميع · الآية ${arabicDigits(ayah)} من ${arabicDigits(count)}';

  static const meccan = 'مكية';
  static const medinan = 'مدنية';
  static String frameTitle(String name) => 'سُورَةُ $name';
  static String juzHeader(int a, int b) =>
      a == b ? 'الجزء ${arabicDigits(a)}' : 'الجزءان ${arabicDigits(a)}–${arabicDigits(b)}';

  /// 3 to 10 take the plural (also 103, 110 …).
  static String ayahCount(int n) {
    final last = n % 100;
    final word = last >= 3 && last <= 10 ? 'آيات' : 'آية';
    return '${arabicDigits(n)} $word';
  }
}
