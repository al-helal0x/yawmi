// OWNER: Member 4. Arabic strings for schedule screens.
class ScheduleStrings {
  ScheduleStrings._();
  static const today = 'اليوم';

  // the short view of today (navigation_ui.md §3)
  static const needsYou = 'يحتاجك اليوم';
  static const restOfDay = 'بقية اليوم';
  static const showFullDay = 'اعرض اليوم كاملاً';
  static const showShortDay = 'اعرض المختصر';

  /// Title of a margin segment in "now and next" (phase 4 rule N).
  static const marginTitle = 'هامش';

  /// Titles of the generated prayer blocks (phase 4 rule P).
  static String generatedPrayerTitle(String prayer) =>
      const {'fajr': 'صلاة الفجر', 'dhuhr': 'صلاة الظهر', 'asr': 'صلاة العصر', 'maghrib': 'صلاة المغرب', 'isha': 'صلاة العشاء'}[prayer] ?? 'صلاة';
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

  // «تأخرت» (contracts/today_v2.md §3)
  static const lateButton = 'تأخرت';
  static const lateTitle = 'كم دقيقة نؤخّر؟';
  static const lateOther = 'غيرها';
  static const lateOtherHint = 'بالدقائق (1 إلى 180)';
  static const lateFixed = 'ثابت';
  static const lateFlexible = 'مرن';
  static String lateMoved(String before, String after) => '$before ← $after';
  static String lateSame(String time) => 'كما هي · $time';
  static const latePreview = 'هكذا يصير باقي يومك';
  static const lateNote = 'المواعيد الثابتة والصلوات لا تتحرك، والفراغ يمتص التأخير. تغيير اليوم وحده.';
  static const lateNoRoom = 'لم يبق لها وقت';
  static const lateNoChange = 'لا تتغير أي كتلة';
  static const lateApply = 'طبّق';
  static const lateApplied = 'طُبّقت المواعيد الجديدة';

  // steps and progress (contracts/today_v2.md §2)
  static const stepsTitle = 'روتينك';
  static const stepsAll = 'اعرض الكل';
  static const stepDone = 'تم';
  static const stepNow = 'الآن';
  static const stepUpcoming = 'قادم';
  static const stepSkipped = 'تخطيته';
  static String progress(int done, int total) => 'أنجزت $done من $total';

  // now card (contracts/today_v2.md §1)
  static const nowSkip = 'تخطَّ';
  static const nowLabel = 'الآن';
  static String nowLeft(String duration) => 'الآن · بقي $duration';
  static const undo = 'تراجع';
  static String nowDoneSaved(String title) => 'تم: $title';
  static String nowSkippedSaved(String title) => 'تخطَّيت: $title';
  static const saveRetry = 'لم يكتمل الحفظ، حاول مرة أخرى';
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
  static const routinePlace = 'مكان الروتين';
  static const tripsSection = 'الرحلات';
  static const tripsHint = 'تُحفظ الرحلتان مع الروتين وتتبعان أوقاته تلقائياً (حتى لو تغيّر وقت الدوام أو تعلّم المتوسط).';
  static const tripBefore = 'رحلة الذهاب (قبل الروتين)';
  static const tripAfter = 'رحلة العودة (بعد الروتين)';
  static const tripFrom = 'من';
  static const tripTo = 'إلى';
  static const tripMin = 'مدة الرحلة (دقيقة)';
  static const tripPrefilled = 'عُبّئت تلقائياً من رحلاتك السابقة، ويمكنك تعديلها';
  static const noTripBeforeToday = 'لا رحلة ذهاب اليوم';
  static const noTripAfterToday = 'لا رحلة عودة اليوم';
  static const tripDiffToday = 'مدة مختلفة اليوم (دقيقة)';
  static const tripNeeds = 'الرحلة تحتاج مكان الروتين ومكاناً للطرف الآخر ومدة صحيحة';
  static const tripBadDuration = 'مدة الرحلة غير صحيحة';
  static const tripLegLabel = 'رحلة';
  static const goTrip = 'ذهاب';
  static const backTrip = 'عودة';
  static const tripsTitleToday = 'مهام اليوم';
  static const tasksTitle = 'مهام اليوم';
  static const taskHint = 'أضف مهمة سريعة…';
  static const taskAdd = 'إضافة';
  static const tasksAll = 'كل المهام';
  static String tasksMore(int n) => '+ $n أخرى';
  static const taskUrgent = 'مستعجلة';
  static const taskDue = 'مستحقة';
  static const tasksEmpty = 'لا مهام مفتوحة. أضف أول مهمة من الحقل أعلاه';
  static const tasksCardTitle = 'المهام';
  static const tasksTabToday = 'اليوم';
  static const tasksTabTomorrow = 'غداً';
  static const tasksTabOther = 'يوم آخر';
  static const tasksDoneEarly = 'تم مسبقاً';
  static const tasksPrevDay = 'اليوم السابق';
  static const tasksNextDay = 'اليوم التالي';

  /// The date under the switch; the year is added when it is not this year's.
  static String tasksDayLabel(DateTime day, DateTime today) => day.year == today.year ? dateLabel(day) : '${dateLabel(day)} ${day.year}';
  static const tasksTabEmpty = 'لا مهام هنا.';
  static const tasksNew = '+ مهمة';
  static const freeSheetTitle = 'ماذا أفعل؟';
  static const freeTaskToday = 'من مهام اليوم';
  static const freeTaskTomorrow = 'من مهام الغد';
  static String freeAsk(int minutes) {
    final r = minutes % 100;
    return 'ماذا أفعل في $minutes ${r >= 3 && r <= 10 ? 'دقائق' : 'دقيقة'}؟';
  }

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
