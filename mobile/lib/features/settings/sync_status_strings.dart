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

  // conflicts (contracts/sync_v2.md §4)
  static const conflictWaiting = 'يوجد تعارض بانتظار اختيارك';
  static String conflictsTitle(int n) => 'التعارضات: $n';
  static const conflictHint = 'تغيّر هذا السجل هنا وفي مكان آخر. اختر النسخة التي تبقى.';
  static const mine = 'نسختي';
  static const theirs = 'الأحدث';
  static const theirsAt = 'وقت «الأحدث»';
  static const changedMeanwhile = 'تغيّر السجل للتو. راجع النسختين ثم اختر.';
  static const empty = '—';
  static const yes = 'نعم';
  static const no = 'لا';

  static const records = {
    'user_settings': 'الإعدادات',
    'places': 'مكان',
    'goals': 'هدف',
    'routines': 'روتين',
    'events': 'موعد',
    'trips': 'تنقّل',
    'sleep_logs': 'نوم',
    'activities': 'نشاط',
    'journal_entries': 'يومية',
    'ideas': 'فكرة أو مهمة',
    'quran_segments': 'مقطع محفوظ',
    'quran_tests': 'اختبار حفظ',
    'habits': 'عادة',
    'habit_logs': 'سجل عادة',
    'step_lists': 'قائمة خطوات',
    'step_logs': 'سجل خطوة',
  };

  static const fields = {
    'title': 'العنوان',
    'name': 'الاسم',
    'display_name': 'الاسم',
    'body': 'النص',
    'notes': 'الملاحظات',
    'note': 'ملاحظة',
    'kind': 'النوع',
    'status': 'الحالة',
    'priority': 'الأولوية',
    'tags': 'الوسوم',
    'color': 'اللون',
    'active': 'مفعّل',
    'date': 'التاريخ',
    'entry_date': 'التاريخ',
    'start_date': 'تاريخ البدء',
    'start_time': 'وقت البدء',
    'end_time': 'وقت الانتهاء',
    'starts_at': 'البداية',
    'ends_at': 'النهاية',
    'started_at': 'البداية',
    'ended_at': 'النهاية',
    'duration_min': 'المدة بالدقائق',
    'weekly_target_min': 'الهدف الأسبوعي بالدقائق',
    'city': 'المدينة',
    'theme': 'المظهر',
    'value': 'القيمة',
    'target': 'الهدف',
    'unit': 'الوحدة',
    'state': 'الحالة',
    'steps': 'الخطوات',
    'deleted_at': 'محذوف',
  };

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
