// OWNER: Member 4. Arabic strings for schedule screens.
class ScheduleStrings {
  ScheduleStrings._();
  static const today = 'اليوم';
  static const week = 'الأسبوع';
  static const routines = 'الروتين الأسبوعي';
  static const addRoutine = 'إضافة روتين';
  static const editRoutine = 'تعديل الروتين';
  static const addEvent = 'إضافة حدث';
  static const editEvent = 'تعديل الحدث';
  static const anchorToPrayer = 'اربط بوقت الصلاة';
  static const anchorHint = 'يتحرك الحدث تلقائياً مع تغيّر مواقيت الصلاة (التاريخ أو الموقع)';
  static const resultTime = 'الوقت الناتج';
  static const approxTimes = 'أوقات تقريبية';
  static const bedtimeMark = 'موعد النوم';
  static const noBlocks = 'لا توجد مواعيد لهذا اليوم';
  static const noBlocksHint = 'أضف روتينك الأسبوعي ليظهر جدولك وفراغاتك هنا.';
  static const noRoutines = 'لم تضف أي روتين بعد';
  static const freeTime = 'وقت فراغ';
  static String gapMinutes(int usable, int raw) => 'متاح $usable د من $raw د';
  static const investableCommute = 'مواصلات قابلة للاستثمار';
  static const start = 'ابدأ';
  static const done = 'تم';
  static const noSuggestions = 'لا توجد اقتراحات (أضف أهدافاً أسبوعية)';
  static const todayActivities = 'أنشطة اليوم';
  static const started = 'بدأ النشاط';
  static const skipToday = 'تخطَّ اليوم';
  static const editToday = 'عدّل لهذا اليوم';
  static const delete = 'حذف';
  static const markDone = 'تم';
  static const free = 'متاح';
  static const commute = 'مواصلات';
  static const blocks = 'مواعيد';
  static const prevWeek = 'الأسبوع السابق';
  static const nextWeek = 'الأسبوع التالي';

  // form
  static const title = 'العنوان';
  static const kind = 'النوع';
  static const days = 'الأيام';
  static const day = 'اليوم';
  static const startMode = 'البداية';
  static const endMode = 'النهاية';
  static const fixedTime = 'وقت ثابت';
  static const prayerRelative = 'مرتبط بصلاة';
  static const afterPrevious = 'بعد السابق';
  static const duration = 'مدة';
  static const prayer = 'الصلاة';
  static const offsetMin = 'الإزاحة (دقيقة، سالبة = قبل)';
  static const durationMin = 'المدة (دقيقة)';
  static const time = 'الوقت';
  static const pickTime = 'اختر الوقت';
  static const order = 'الترتيب';
  static const companionGoal = 'هدف مرافق (لاستثمار المواصلات)';
  static const none = 'بدون';
  static const active = 'مفعّل';
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const required = 'مطلوب';
  static const invalid = 'قيمة غير صحيحة';
  static const pickDay = 'اختر يوماً واحداً على الأقل';
  static const afterPreviousHint = 'تبدأ عند نهاية الكتلة التي قبلها حسب الترتيب';
  static const startsAt = 'يبدأ';
  static const endsAt = 'ينتهي';
  static const endBeforeStart = 'النهاية يجب أن تكون بعد البداية';
  static const scopeAll = 'كل الأيام';
  static const scopeDay = 'هذا اليوم فقط';
  static const scopePick = 'اليوم المعدَّل';
  static const dayOff = 'إيقاف الروتين في هذا اليوم';
  static const scopeHint = 'التعديل على «كل الأيام» يغيّر الأساس لكل الأيام؛ و«هذا اليوم فقط» يحفظ استثناءً لذلك اليوم داخل الروتين نفسه.';
  static const customDays = 'بتعديلات لأيام معيّنة';
  static const route = 'المسار';
  static const fromPlace = 'من';
  static const toPlace = 'إلى';
  static const marginOverride = 'هامش هذه الرحلة (دقيقة، فارغ = من الإعدادات)';
  static const learnToggle = 'تعلّم متوسط وقت الانتهاء';
  static const learnHint = 'يتحرك وقت الانتهاء في الأيام القادمة حسب ما حدث فعلاً (آخر 8 مرات لكل يوم أسبوع)';
  static const finishedNow = 'أنهيتها الآن';
  static const finishedAt = 'أنهيتها في وقت…';
  static const finishedSaved = 'سُجّل الوقت الفعلي';
  static const resetLearning = 'إعادة الضبط (إيقاف التعلّم)';
  static const learningStopped = 'أُوقف التعلّم لهذا الروتين';
  static const ledgerTitle = 'حساب الوقت';
  static const accountMargin = 'هوامش الرحلات';
  static const accountFree = 'وقت فراغ';
  static const accountCrumbs = 'فتات (أقل من 15 د)';
  static const confirmDelete = 'حذف هذا الروتين؟';

  static const weekDays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد']; // ISO 1..7
  static const months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

  static String dateLabel(DateTime d) => '${weekDays[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';

  static String duration2(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m د';
    if (m == 0) return '$h س';
    return '$h س $m د';
  }
}
