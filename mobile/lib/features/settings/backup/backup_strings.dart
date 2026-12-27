// OWNER: Member 4. Arabic strings for backup & restore.
class BackupStrings {
  BackupStrings._();
  static const section = 'النسخ الاحتياطي والبيانات';
  static const hint = 'النسخة الكاملة تحوي كل بياناتك الشخصية (الموقع والنوم واليوميات…)، فاحفظها في مكان آمن.';
  static const exportJson = 'تصدير نسخة كاملة (JSON)';
  static const exportCsv = 'تصدير جدول (CSV)';
  static const pickTable = 'اختر الجدول';
  static const import = 'استيراد';
  static const includeSettings = 'استيراد الإعدادات';
  static const includeSettingsHint = 'يستبدل إعداداتك الحالية إن كانت النسخة أحدث';
  static const exporting = 'جارٍ التصدير…';
  static const exportDone = 'تم تجهيز الملف للمشاركة';
  static const exportFailed = 'تعذّر التصدير';
  static const emptyTable = 'هذا الجدول فارغ';
  static const readFailed = 'تعذّرت قراءة الملف';

  static const previewTitle = 'معاينة الاستيراد';
  static const reportTitle = 'تقرير الاستيراد';
  static const previewNote = 'لم يُكتب شيء بعد. راجع الأعداد ثم أكّد.';
  static const mergeNote = 'الدمج: تُضاف العناصر الجديدة، وتُستبدل الأقدم محلياً، وتُترك الأحدث.';
  static const table = 'الجدول';
  static const colNew = 'جديد';
  static const colUpdated = 'محدّث';
  static const colSkipped = 'متجاهل';
  static const colInvalid = 'غير صالح';
  static const warnings = 'تحذيرات';
  static const strippedColumns = 'أعمدة أُزيلت';
  static const confirm = 'تأكيد الاستيراد';
  static const cancel = 'إلغاء';
  static const done = 'تم';
  static const applying = 'جارٍ الاستيراد…';
  static const nothingToImport = 'لا توجد تغييرات لاستيرادها';
  static String failedRows(int n) => 'تعذّرت كتابة $n صف';
  static String summary(int n, int u) => 'أُضيف $n وحُدّث $u';
  static const syncing = 'ستُرفع البيانات المستوردة إلى حسابك تلقائياً عند توفر الاتصال.';

  static const tableNames = {
    'user_settings': 'الإعدادات',
    'places': 'الأماكن',
    'goals': 'الأهداف',
    'routines': 'الروتين',
    'events': 'الأحداث',
    'trips': 'الرحلات',
    'sleep_logs': 'سجلات النوم',
    'activities': 'الأنشطة',
    'journal_entries': 'اليوميات',
    'ideas': 'الأفكار',
    'prayer_cache': 'مواقيت الصلاة (كاش)',
    'quran_segments': 'مقاطع الحفظ',
    'quran_tests': 'سجل التسميع',
    'habits': 'العادات',
    'habit_logs': 'سجل العادات',
    'step_lists': 'قوائم الروتين',
    'step_logs': 'سجل الخطوات',
  };
}
