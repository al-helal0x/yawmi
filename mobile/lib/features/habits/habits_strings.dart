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

  // Routines (round M).
  static const routines = 'الروتين';
  static const addRoutineShort = '+ قائمة';
  static const noRoutines = 'لا توجد قوائم بعد';
  static const noRoutinesHint = 'رتّب خطواتك بالترتيب الذي يناسبك.';
  static const newRoutine = 'قائمة جديدة';
  static const editRoutine = 'تعديل القائمة';
  static const routineName = 'اسم القائمة';
  static const routineNameRequired = 'اكتب اسم القائمة';
  static const startsAt = 'تبدأ الساعة';
  static const days = 'الأيام';
  static const steps = 'الخطوات';
  static const stepName = 'عنوان الخطوة';
  static const stepMinutes = 'دقائق';
  static const addStep = '+ خطوة';
  static const moveUp = 'إلى الأعلى';
  static const moveDown = 'إلى الأسفل';
  static const removeStep = 'إزالة الخطوة';
  static const stepsInvalid = 'أضف خطوة على الأقل، ولكل خطوة عنوان ومدة من 1 إلى 240 دقيقة';
  static const saveRoutine = 'حفظ القائمة';
  static const deleteRoutine = 'حذف القائمة';
  static const deleteRoutineQuestion = 'حذف القائمة؟';
  static const deleteRoutineBody = 'ستُحذف القائمة ولن يظهر سجلها.';
  static const routineNotFound = 'هذه القائمة غير موجودة.';
  static const stepDone = 'تم';
  static const stepSkip = 'تخطَّ';
  static const stepSkipped = 'متخطّاة';
  static const undo = 'تراجع';
  static const now = 'الآن';
  static const nextStep = 'الخطوة الحالية';
  static const notToday = 'ليست من قوائم اليوم.';
  static const doneSteps = 'الخطوات المنجزة';
  static String minutesLeft(int n) => 'الآن · بقي $n دقيقة';
  static String stepCount(int n) => 'عدد الخطوات: $n';
  static String stepsSummary(int done, int total, String end) => '$done من $total · ينتهي $end';
  static String todayCount(int done, int total) => 'اليوم $done من $total';
  static String shortMinutes(int n) => '$n د';

  // Year, review and week stats (round M).
  static const yearLink = 'سنتك';
  static const statsLink = 'إحصاءات الأسبوع';
  static String yearTitle(int year) => 'سنتك $year';
  static String bestMonth(String month) => 'أعلى شهر: $month';
  static String yearSpan(int from, String fromMonth, int to, String toMonth) =>
      'من $from% في $fromMonth إلى $to% في $toMonth';

  static const reviewTitle = 'مراجعة أسبوعك';
  static const later = 'لاحقاً';
  static String youDid(int done, int expected) => 'أنجزت $done من $expected';
  static const emptyWeek = 'لا عادات محسوبة في هذا الأسبوع.';
  static const wentWell = 'ما سار جيداً';
  static const betterPlace = 'يحتاج مكاناً أنسب';
  static const moveToMorning = 'انقلها إلى الصباح';
  static String times(int n) => n == 1
      ? 'مرة واحدة'
      : n == 2
          ? 'مرتين'
          : n <= 10
              ? '$n مرات'
              : '$n مرة';
  static String lowerTo(int n) => 'خفّضها إلى ${times(n)}';
  static String lowerBody(int n) => 'ستصبح العادة ${times(n)} في الأسبوع.';
  static const lowerConfirm = 'تأكيد';
  static const howWasWeek = 'كيف كان أسبوعك؟';
  static const moods = {2: 'متعب', 3: 'عادي', 4: 'جيد', 5: 'ممتاز'};
  static const startNewWeek = 'ابدأ الأسبوع الجديد';

  static const statsTitle = 'أسبوعك';
  static const previousWeek = 'السابق';
  static const nextWeek = 'التالي';
  static const timeOnAreas = 'وقت على مجالاتك';
  static String lastWeek(String duration) => 'الأسبوع السابق: $duration';
  static const dayByDay = 'يوماً بيوم';
  static const hours = 'ساعات';
  static const whereTime = 'أين ذهب وقتك';
  static const noTime = 'لا يوجد وقت مسجّل في هذا الأسبوع.';
  static const earlierGoal = 'هدف سابق';
  static String topDay(String day) => '$day أكثر أيامك وقتاً';
  static String topDayBody(String total, String part, String area) => '$total، منها $part في «$area».';
  static String duration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m د';
    return m == 0 ? '$h س' : '$h س $m د';
  }

  // Today card (round M).
  static const addRoutine = 'أضف روتيناً';
  static const openRoutines = 'كل القوائم';
  static String stepsDone(int done, int total) => '$done من $total';
  static const noRoutineToday = 'الروتين: لا قوائم لهذا اليوم';
  static const noStepLeft = 'لا خطوات متبقية اليوم.';
  static String currentStep(String title) => 'الخطوة الحالية: $title';
}
