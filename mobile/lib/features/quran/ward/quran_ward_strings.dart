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
  static String ayatRange(int from, int to) => from == to ? 'الآية $from' : 'الآيات $from – $to';
  static String pageInfo(int page, int halves) => 'صفحة $page · ${halves == 1 ? 'نصف صفحة' : 'صفحة كاملة'}';
  static String promptStart(int ayah) => 'ابدأ من الآية $ayah';

  static const zeroErrors = 'بلا أخطاء';
  static const errorsLabel = 'عدد الأخطاء';
  static const record = 'سجّل';
  static const couldNotContinue = 'لم أستطع المتابعة';
  static const errorsRange = 'اكتب عدداً من 0 إلى $kMaxTypedErrors';

  static const startDirect = 'مباشرة';
  static const startCued = 'بعد تذكير';
  static const startNone = 'لم أستحضرها';

  static const other = 'سمّعتُ لغيري';

  static const saved = 'تم التسجيل';
  static const saveError = 'تعذّر حفظ التسجيل، حاول مرة أخرى.';
  static const reveal = 'اكشف للتصحيح';
  static const tapAyah = 'المس الآية التي فيها خطأ لتعليمها.';
  static const textUnavailable = 'النص غير متاح الآن، ويمكنك تعليم الآيات بأرقامها.';
  static const more = 'أكثر من ذلك…';
  static const reciteFromMemory = 'سمّع من حفظك';
  static const howManyErrors = 'كم خطأ؟';
  static String lastRecited(int days) {
    if (days <= 0) return 'آخر تسميع: اليوم';
    if (days == 1) return 'آخر تسميع: أمس';
    if (days == 2) return 'آخر تسميع: قبل يومين';
    final rest = days % 100;
    final unit = rest >= 3 && rest <= 10 ? 'أيام' : (rest >= 11 ? 'يوماً' : 'يوم');
    return 'آخر تسميع: قبل $days $unit';
  }
  static const undo = 'تراجع عن السابق';
  static const postpone = 'أجّل هذا';
  static const sessionDone = 'اكتملت مقاطع هذه الجلسة.';
  static const reciteAgain = 'سمّع من جديد';
  static const noSurahSegments = 'لا يوجد محفوظ مضاف في هذه السورة.';
  static String surahTitle(int number) => 'تسميع ${surah(number)}';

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
