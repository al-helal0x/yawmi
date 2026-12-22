// OWNER: Member 4. Arabic strings of the "حالة المزامنة" screen (contracts/phase4_field.md §9). Neutral words only.
class SyncStatusStrings {
  SyncStatusStrings._();
  static const title = 'حالة المزامنة';
  static const open = 'التفاصيل';

  static const idle = 'متزامن';
  static const syncing = 'جارٍ المزامنة…';
  static const offline = 'لا يوجد اتصال؛ تُرسل التغييرات عند عودته';
  static const retrying = 'ستُعاد المحاولة تلقائياً';
  static const signInAgain = 'سجّل الدخول من جديد';
  static const demo = 'المزامنة غير مفعّلة في وضع التجربة';

  static const lastSuccess = 'آخر مزامنة ناجحة';
  static const never = 'لا توجد بعد';

  static const unsentTitle = 'تغييرات بانتظار الإرسال';
  static const unsentNone = 'لا شيء بانتظار الإرسال';
  static String unsentRow(String table, int n) => '$table: $n';

  static const eventsTitle = 'آخر الأحداث';
  static const noEvents = 'لا أحداث بعد';

  static const tryNow = 'جرّب الآن';
  static const copy = 'نسخ التشخيص';
  static const copied = 'تم النسخ';
  static const copyHint = 'يضم النص سجل الأحداث وإصدار التطبيق والمنصة فقط، بلا محتوى بياناتك.';

  // event kinds
  static const kinds = {
    'ok': 'تمت المزامنة',
    'offline': 'بلا اتصال',
    'auth': 'تجديد الجلسة',
    'sign_in_again': 'يلزم تسجيل الدخول من جديد',
    'watchdog': 'تشغيلة طالت فتُركت وستُعاد',
    'remote_error': 'ردّ غير متوقع من الخادم',
    'error': 'حالة غير متوقعة',
    'realtime_down': 'انقطع التحديث الفوري',
    'realtime_up': 'عاد التحديث الفوري',
  };
}
