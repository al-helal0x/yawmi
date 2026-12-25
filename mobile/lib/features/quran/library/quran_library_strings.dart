// OWNER: Member 5. Wording of "محفوظي" (the memorization library). Neutral: no blame, no pressure. No Quran text.
class QuranLibraryStrings {
  QuranLibraryStrings._();

  static const title = 'محفوظي';
  static const todayLink = 'ورد اليوم';
  static const todayLinkHint = 'ما تراجعه اليوم وما تحفظه';

  // off state
  static const offTitle = 'حفظ القرآن ومراجعته';
  static const offBody = 'سجّل ما حفظتَه بأرقام السور والآيات فقط، ويقترح التطبيق كل يوم وِردك ومواضع للاستحضار. '
      'لا يُحفظ أي نص قرآني، وكل شيء يعمل دون إنترنت.';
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
  static String ayat(int from, int to) => from == to ? 'الآية $from' : 'الآيات $from–$to';
  static String pageNo(int p) => 'ص $p';
  static String segmentCount(int n) => '($n)';
  static String rating(String v) => 'تقييم $v';
}
