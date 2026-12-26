// OWNER: Member 5. Wording of "محفوظي" (the memorization library). Neutral: no blame, no pressure. No Quran text.
class QuranLibraryStrings {
  QuranLibraryStrings._();

  static const title = 'محفوظي';
  static const todayLink = 'ورد اليوم';
  static const todayLinkHint = 'ما تراجعه اليوم وما تحفظه';

  // off state
  static const offTitle = 'حفظ القرآن ومراجعته';
  static const offBody = 'سجّل ما حفظتَه بأرقام السور والآيات، ويقترح التطبيق كل يوم وِردك ومواضع للاستحضار. '
      'كل شيء يعمل دون إنترنت.';
  static const enable = 'تفعيل';
  static const disable = 'إيقاف الميزة';
  static const disableTitle = 'إيقاف حفظ القرآن؟';
  static const disableBody = 'يتوقف ورد اليوم فقط، وتبقى مقاطعك وسجل تسميعك محفوظة، ويمكنك التفعيل لاحقاً.';
  static const cancel = 'إلغاء';
  static const confirm = 'تأكيد';

  // settings
  static const settingsTitle = 'الإعدادات';
  static const nearMin = 'دقائق القريبة (0 إلى 120)';
  static const farMin = 'دقائق الكتلة البعيدة (0 إلى 240)';
  static const secPerPage = 'ثواني الصفحة الواحدة (30 إلى 600)';
  static const restDays = 'يوم الراحة';
  static const saveSettings = 'حفظ الإعدادات';
  static const settingsSaved = 'حُفظت الإعدادات';
  static const numberInvalid = 'أدخل رقماً صحيحاً ضمن الحدود';
  static const weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد']; // ISO 1..7

  // the home of "محفوظي"
  static const wardNoSegments = 'أضف محفوظك ليظهر وردك';
  static const wardNothing = 'لا شيء لليوم';
  static const wardNear = 'القريبة';
  static const wardBlock = 'الكتلة';
  static const wardPrompts = 'مواضع الاستحضار';
  static String wardCount(String name, int done, int total) => '$name: $done من $total';
  // the ward card (design 08)
  static const wardAllDone = 'اكتمل ورد اليوم';
  static const wardContinue = 'تابع التسميع';
  static const wardStart = 'ابدأ التسميع';
  static const wardOpen = 'عرض الورد';
  static const wardAddFirst = 'أضف محفوظك';
  static String wardProgress(int done, int total) => '$todayLink · أنجزت $done من $total';
  static String wardNext(String surah, int from, int to) => from == to ? 'التالي: $surah $from' : 'التالي: $surah $from – $to';
  static const juzMapTitle = 'خريطة الأجزاء';
  static const surahsTitle = 'الأحوج للمراجعة أولاً';
  static const solid = 'متين';
  static const soon = 'يقترب موعده';
  static const weak = 'يحتاج تثبيتاً';
  static const none = 'لا محفوظ';
  static const unreadable = 'تعذّر عرض المحفوظ الآن';
  static String segmentsOfSurah(int n) => n == 1 ? 'مقطع واحد' : (n == 2 ? 'مقطعان' : (n <= 10 ? '$n مقاطع' : '$n مقطعاً'));

  // surah screen
  static const noSuchSurah = 'لا توجد سورة بهذا الرقم';
  static const openInMushaf = 'افتح في المصحف';
  static const reciteSurah = 'سمّع هذه السورة الآن';
  static const neverRecited = 'لا تسميع بعد';
  static const couldNotContinue = 'لم أستطع المتابعة';
  static const stumblesTitle = 'آيات التعثر';
  static const noStumbles = 'لا آيات معلّمة';
  static String surahTitle(String name) => 'سورة $name';
  static String errorCount(int n) => n == 0 ? 'بلا أخطاء' : 'الأخطاء: $n';
  static String lastRecitation(String date, String? result) =>
      result == null ? 'آخر تسميع $date' : 'آخر تسميع $date · $result';
  static String daysAgo(int n) => n == 0
      ? 'اليوم'
      : (n == 1 ? 'أمس' : (n == 2 ? 'قبل يومين' : (n <= 10 ? 'قبل $n أيام' : 'قبل $n يوماً')));
  static String stumbledAt(List<int> ayat) => 'تعثّر في ${ayat.join(' و')}';
  static String juzSpan(int a, int b) => a == b ? 'الجزء $a' : 'الأجزاء $a – $b';
  static String stumble(int ayah, int times) => times == 1 ? 'الآية $ayah' : 'الآية $ayah (×$times)';

  // add
  static const addTitle = 'إضافة محفوظ';
  static const fromLabel = 'من';
  static const toLabel = 'إلى';
  static const surahLabel = 'السورة';
  static const ayahLabel = 'الآية';
  static const ratingLabel = 'تقييمك لحفظه';
  static const isNew = 'حفظ جديد';
  static const isNewHint = 'يدخل في المراجعة القريبة حتى يستقر';
  static const add = 'إضافة';
  static const rangeInvalid = 'تحقق من السورة والآية: المدى غير صحيح';
  static const previewEmpty = 'اكتب رقمي الآيتين لترى ما سيُضاف';
  static const allExist = 'هذا المدى مضاف بالفعل';
  static String ratingValue(int v) => '$v من 10';
  static String preview(int add, int skip) {
    final a = add == 1 ? 'سيُضاف مقطع واحد' : 'سيُضاف $add مقاطع';
    if (skip == 0) return a;
    final s = skip == 1 ? 'ويُتخطى مقطع واحد لوجوده' : 'ويُتخطى $skip لوجودها';
    return '$a $s';
  }
  static String added(int n) => n == 1 ? 'أُضيف مقطع واحد' : 'أُضيف $n مقاطع';

  // list
  static const listTitle = 'مقاطعي';
  static const empty = 'لم تضف محفوظاً بعد';
  static const deleteTitle = 'حذف المقطع؟';
  static const deleteBody = 'يُزال المقطع من قائمتك.';
  static const delete = 'حذف';
  static const deleted = 'حُذف المقطع';
  static const fullPage = 'صفحة';
  static const halfPage = 'نصف صفحة';
  static String ayat(int from, int to) => from == to ? 'الآية $from' : 'الآيات $from – $to';
  static String pageNo(int p) => 'ص $p';
  static String segmentCount(int n) => '($n)';
  static String rating(String v) => 'تقييم $v';
}
