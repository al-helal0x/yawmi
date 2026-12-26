// OWNER: Member 5
class GoalsStrings {
  GoalsStrings._();
  static const title = 'الأهداف';
  static const add = 'هدف جديد';
  static const edit = 'تعديل الهدف';
  static const emptyTitle = 'لا توجد أهداف بعد';
  static const emptyHint = 'أضف هدفاً أسبوعياً ليقترح عليك التطبيق ما تفعله في أوقات الفراغ';
  static const weekProgress = 'تقدّم هذا الأسبوع';
  static const noTarget = 'بلا هدف أسبوعي';
  static const completed = 'اكتمل هذا الأسبوع ✓';
  static const logQuick = 'تسجيل إنجاز';
  static const logHistory = 'السجل';
  static const logSaved = 'سُجّل الإنجاز';
  static const logTitle = 'سجل الإنجاز';
  static const logEmpty = 'لا إنجازات مسجّلة لهذا الهدف';
  static const logCustom = 'مدة أخرى (دقائق)';
  static const logAdd = 'إضافة';
  static const logDelete = 'حذف';
  static const minutesShort = 'د';
  static const achievementTitle = 'ما أنجزته: اختر الهدف';
  static const fieldTitle = 'اسم الهدف';
  static const fieldDomain = 'المجال';
  static const fieldTarget = 'الهدف الأسبوعي (بالدقائق)';
  static const fieldActive = 'نشط';
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const delete = 'حذف الهدف';
  static const deleteConfirm = 'حذف هذا الهدف؟ لن تُحذف أنشطته المسجّلة.';
  static const titleRequired = 'اسم الهدف مطلوب';
  static const targetInvalid = 'أدخل رقماً صحيحاً';
  static String progress(int done, int target) => '$done / $target دقيقة';
  static String remaining(int m) => 'متبقٍ $m دقيقة';
  static String quickLabel(int m) => '+$m د';
  // card summary (design 05)
  static String weekMinutes(int done, int target) => '$done من $target دقيقة';
  static String weekPages(int done, int target) => '$done من $target صفحة';
  static String thisWeek(String what) => 'هذا الأسبوع: $what';
  // quick log (phase 3b)
  static const quickLogHint = 'دقائق أخرى';
  static const quickLogDo = 'سجّل';
  static const quickLogInvalid = 'أدخل دقائق صحيحة (من 1 إلى 1440)';
  static String todayTotal(int m) => 'اليوم: $m د';
  static String loggedMinutes(int m) => 'سُجّل +$m د';
}
