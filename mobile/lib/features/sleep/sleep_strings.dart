// OWNER: Member 5
class SleepStrings {
  SleepStrings._();
  static const title = 'النوم';
  static const lastNight = 'الليلة الأخيرة';
  static const slept = 'نمت';
  static const woke = 'استيقظت';
  static const duration = 'المدة';
  static const emptyTitle = 'لا توجد بيانات نوم بعد';
  static const emptyHint = 'اربط ساعتك أو سجّل نومك يدوياً لترى نمطك';
  static const sourceWatch = 'من الساعة';
  static const sourceManual = 'يدوي';
  static const chartTitle = 'آخر 14 يوماً (بالساعات)';
  static const average = 'متوسط النوم';
  static const history = 'السجل';
  static const addManual = 'تسجيل يدوي';
  static const editManual = 'تعديل النوم';
  static const connectWatch = 'ربط الساعة';
  static const syncing = 'جارٍ المزامنة…';
  static const connectDenied = 'لم يُمنح إذن بيانات الصحة. فعّله من Health Connect أو تطبيق الصحة ثم أعد المحاولة.';
  static const connectUnsupported = 'بيانات الصحة غير متاحة على هذا الجهاز أو المحاكي. يمكنك التسجيل يدوياً.';
  static const fieldStart = 'وقت النوم';
  static const fieldEnd = 'وقت الاستيقاظ';
  static const fieldQuality = 'جودة النوم';
  static const fieldNotes = 'ملاحظات';
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const delete = 'حذف';
  static const deleteConfirm = 'حذف سجل النوم هذا؟';
  static const endBeforeStart = 'وقت الاستيقاظ يجب أن يكون بعد وقت النوم';
  static const tooLong = 'المدة أطول من 24 ساعة';
  static const qualities = ['سيئة', 'ضعيفة', 'متوسطة', 'جيدة', 'ممتازة'];
  static String afterFajr(String d) => 'استيقظت بعد الفجر بـ $d';
  static String beforeFajr(String d) => 'استيقظت قبل الفجر بـ $d';
  static String atFajr() => 'استيقظت مع الفجر';
  static String fajrAt(String t) => 'الفجر $t';
  static String synced(int n) => n == 0 ? 'لا جديد للمزامنة' : 'تمت مزامنة $n ليلة';
}
