// OWNER: Member 4. Arabic strings of the daily ward and of its card on the today page. No Quran text.
import 'quran_ward_logic.dart';

class QuranWardStrings {
  QuranWardStrings._();

  static const title = 'ورد اليوم';
  static const cardTitle = 'ورد القرآن';
  static const library = 'محفوظي';
  static const open = 'افتح الورد';

  static const offText = 'ورد القرآن يرتّب لك مراجعة محفوظك يوماً بيوم. يمكنك تفعيله من «محفوظي».';
  static const goEnable = 'الذهاب إلى «محفوظي»';
  static const addMemorised = 'أضف محفوظك';
  static const nothingToday = 'لا يوجد في ورد اليوم مقاطع مقترحة.';
  static const loadError = 'تعذّر عرض الورد الآن.';

  static const near = 'القريبة';
  static const block = 'الكتلة';
  static const prompts = 'مواضع للاستحضار';
  static const assessNote = 'أيام للتعرّف على محفوظك: كتلة أخف ومواضع أكثر.';

  static String progress(int done, int total) => '$done من $total';
  static String cardSection(String name, int done, int total) => '$name: ${progress(done, total)}';

  static String surah(int number) => 'سورة ${surahName(number)}';
  static String range(int page, int from, int to, int halves) =>
      'صفحة $page · ${from == to ? 'الآية $from' : 'الآيات $from–$to'} · ${halves == 1 ? 'نصف صفحة' : 'صفحة كاملة'}';
  static String promptStart(int ayah) => 'ابدأ من الآية $ayah';

  static const zeroErrors = 'بلا أخطاء';
  static const errorsLabel = 'عدد الأخطاء';
  static const record = 'سجّل';
  static const couldNotContinue = 'لم أستطع المتابعة';
  static const errorsRange = 'اكتب عدداً من 0 إلى $kMaxTypedErrors';

  static const startDirect = 'مباشرة';
  static const startCued = 'بعد تذكير';
  static const startNone = 'لم أستحضرها';

  static const details = 'تفاصيل اختيارية';
  static const other = 'سمّعتُ لغيري';
  static const errorAyat = 'آيات الأخطاء';

  static const saved = 'تم التسجيل';
  static const saveError = 'تعذّر حفظ التسجيل، حاول مرة أخرى.';
  static const recordAgain = 'سجّل مرة أخرى';
  static const cancel = 'إلغاء';

  /// The line shown under an item that has a test today.
  static String result(int? errors, String? start) {
    final parts = <String>[
      if (errors == 0) zeroErrors,
      if (errors == kCouldNotContinue) couldNotContinue,
      if (errors != null && errors > 0 && errors != kCouldNotContinue) '$errorsLabel: $errors',
      if (start == 'direct') startDirect,
      if (start == 'cued') startCued,
      if (start == 'none') startNone,
    ];
    return parts.isEmpty ? saved : 'سُجِّل اليوم: ${parts.join(' · ')}';
  }

  static const newTitle = 'الحفظ الجديد';
  static const newAllowed = 'الحفظ الجديد متاح اليوم.';

  static String newPaused(String? reason) => switch (reason) {
        'assess' => 'نبدأ بالتعرّف على محفوظك، والحفظ الجديد بعد ذلك.',
        'rest_day' => 'اليوم راحة من الحفظ الجديد.',
        'stabilize_new' => 'نثبّت الجديد السابق أولاً، ثم نضيف.',
        'consolidate' => 'نقوّي المحفوظ أولاً، ثم نضيف.',
        _ => 'الحفظ الجديد متوقف اليوم.',
      };
}
