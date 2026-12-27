// OWNER: Member 5 (round L). Arabic texts of «عاداتي». No streaks, no points, no blaming wording.
class HabitsStrings {
  static const title = 'عاداتي';
  static const addShort = '+ عادة';
  static const emptyTitle = 'لا توجد عادات بعد';
  static const emptyHint = 'ابدأ بعادة واحدة صغيرة.';
  static const noPct = '—';
  static String monthPct(int pct) => '$pct% هذا الشهر';
  static const edit = 'تعديل';

  static const newTitle = 'عادة جديدة';
  static const editTitle = 'تعديل العادة';
  static const close = 'إغلاق';
  static const name = 'اسم العادة';
  static const nameRequired = 'اكتب اسم العادة';
  static const suggestWater = 'شرب الماء';
  static const suggestWalk = 'المشي';
  static const suggestAdhkar = 'أذكار المساء';
  static const cups = 'أكواب';

  static const howOften = 'كم مرة؟';
  static const daily = 'كل يوم';
  static const someDays = 'أيام محددة';
  static const timesPerWeek = 'مرات في الأسبوع';
  static const pickDay = 'اختر يوماً واحداً على الأقل';

  static const when = 'متى؟';
  static const optional = 'اختياري';
  static const anyTime = 'أي وقت';
  static const afterPrayer = 'بعد صلاة';
  static const atTime = 'ساعة محددة';
  static const pickTime = 'اختر الساعة';

  static const howMeasured = 'كيف تقيسها؟';
  static const check = 'تأشير';
  static const count = 'عدد';
  static const minutes = 'دقائق';
  static const target = 'المستهدف';
  static const unit = 'الوحدة (اختياري)';
  static const targetInvalid = 'اكتب رقماً من 1 فأكثر';

  static const color = 'اللون';
  static String colorLabel(int n) => 'لون $n';

  static const add = 'أضف العادة';
  static const save = 'حفظ';
  static const delete = 'حذف العادة';
  static const deleteQuestion = 'حذف العادة؟';
  static const deleteBody = 'ستُحذف العادة ولن يظهر سجلها.';
  static const deleteConfirm = 'حذف';
  static const cancel = 'إلغاء';

  static const minutesTitle = 'كم دقيقة؟';
  static const minutesInvalid = 'اكتب عدداً من 0 فأكثر';

  static const showMonth = 'عرض الشهر';
  static const thisMonth = 'هذا الشهر';
  static const doneDays = 'أيام الإنجاز';
  static const timeTile = 'وقتها';
  static const tapToCorrect = 'المس يوماً لتصحيحه';
  static const usualDays = 'أيامك المعتادة';
  static String linkedGoal(String title) => 'مرتبطة بهدف «$title»';
  static const notFound = 'هذه العادة غير موجودة.';
  static const previousMonth = 'السابق';
  static const nextMonth = 'التالي';
  static const today = 'اليوم';
  static const week = 'الأسبوع';
  static const month = 'الشهر';
  static const everyDay = 'كل يوم';
  static const doneShare = 'نسبة المنجز';
  static const dailyChartLabel = 'نسبة الإنجاز اليومية';
  static const weekByWeek = 'أسبوعاً بأسبوع';
  static const mostSteady = 'الأكثر ثباتاً';
  static const noData = 'لا توجد بيانات لهذا الشهر.';
  static String percent(int? pct) => pct == null ? noPct : '$pct%';
  static String howMany(String? unit) => unit == null || unit.isEmpty ? 'كم العدد؟' : 'العدد ($unit)';
  static const shortDayNames = ['إثن', 'ثلا', 'أرب', 'خمي', 'جمع', 'سبت', 'أحد'];

  static String dayCount(int done, int total) => '$done من $total عادات';
  static String weekShare(int pct) => 'هذا الأسبوع $pct%';
  static String outOf(int done, int expected) => '$done من $expected';
  static String remaining(String titles) => 'بقي: $titles';
  static const thisWeek = 'هذا الأسبوع';
  static const noneYet = 'أضف أول عادة';
  static const noneDue = 'لا عادات مستحقة اليوم.';
  static const openAll = 'كل العادات';

  /// Index = ISO weekday - 1 (Monday first).
  static const dayLetters = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
  static const dayNames = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  static const months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', //
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
}
