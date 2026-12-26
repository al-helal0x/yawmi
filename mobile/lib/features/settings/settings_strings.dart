// OWNER: Member 4. Arabic strings for settings and onboarding.
class SettingsStrings {
  SettingsStrings._();
  static const title = 'الإعدادات';
  static const onboardingTitle = 'مرحباً بك في يومي';
  static const onboardingIntro = 'أخبرنا بموقعك لنحسب مواقيت الصلاة ونرتّب يومك حولها.';
  static const start = 'ابدأ';
  static const save = 'حفظ';

  // the groups of /settings
  static const groupAccount = 'الحساب';
  static const groupLocation = 'الموقع والصلاة';
  static const groupDay = 'يومي';
  static const groupReminders = 'التذكيرات والتتبع';
  static const groupAppearance = 'المظهر';
  static const groupData = 'بياناتي';
  static const marginShort = 'هامش';
  static const trackingShort = 'التتبع';
  static const fieldShort = 'الميداني';
  static const on = 'مفعّل';
  static const off = 'متوقف';
  static const backupShort = 'النسخ والتصدير';
  static const noticeNoLocation = 'لم يُحدَّد الموقع بعد.';
  static const noticeZone = 'المنطقة الزمنية المحفوظة تختلف عن منطقة جهازك. راجعها.';
  static const saved = 'تم الحفظ';

  static const profile = 'الملف الشخصي';
  static const displayName = 'الاسم';
  static const location = 'الموقع';
  static const city = 'المدينة';
  static const latitude = 'خط العرض';
  static const longitude = 'خط الطول';
  static const useMyLocation = 'حدّد موقعي';
  static const locationDenied = 'لم يُسمح بالوصول إلى الموقع، أدخل الإحداثيات يدوياً';
  static const locationFailed = 'تعذّر تحديد الموقع، أدخل الإحداثيات يدوياً';
  static const locationRequired = 'أدخل خط العرض والطول (أو استخدم موقعك الحالي)';
  static const invalidNumber = 'قيمة غير صحيحة';

  static const prayer = 'مواقيت الصلاة';
  static const prayerMethod = 'طريقة حساب الصلاة';
  static const prayerTiming = 'توقيت الصلوات';
  static const prayerTimingHint = 'الأذان والإقامة ومدة كل صلاة';
  static const timezone = 'المنطقة الزمنية';

  static const schedule = 'الجدول';
  static const weekStartDay = 'بداية الأسبوع';
  static const bedtimeAfterIsha = 'النوم بعد العشاء (دقيقة)';
  static const safetyMargin = 'هامش الأمان للفراغات (%)';
  static const theme = 'المظهر';
  static const themeLight = 'فاتح';
  static const themeDark = 'داكن';
  static const themeSystem = 'حسب النظام';

  static const sleep = 'النوم';
  static const targetBedtime = 'موعد النوم المستهدف';
  static const targetWake = 'موعد الاستيقاظ المستهدف';
  static const bedtimeTolerance = 'هامش موعد النوم (دقيقة)';
  static const wakeTolerance = 'هامش الاستيقاظ (دقيقة)';
  static const notSet = 'غير محدد';
  static const setTime = 'حدّد';
  static const clearTime = 'إزالة';
  static const toleranceRange = 'القيمة بين 5 و180';
  static const bedtimeAnchor = 'موعد النوم مرتبط بصلاة (اختياري)';
  static const wakeAnchor = 'الاستيقاظ مرتبط بصلاة (اختياري)';
  static const fixedTimeOption = 'وقت ثابت';
  static const anchorOffset = 'الإزاحة بالدقائق (سالبة = قبل الصلاة)';
  static const tripMargin = 'هامش الرحلات (دقيقة)';
  static const tripMarginHint = 'مهلة قبل كل رحلة وبعدها، لا تُحسب وقتاً حراً';
  static const sleepHint = 'عند تحديد موعد نوم ثابت ينتهي يومك عنده بدل «العشاء + مدة».';

  static const reminders = 'التذكيرات';
  static const prayerReminders = 'تذكير بالصلاة';
  static const prepReminders = 'تنبيه قبل المواعيد بـ 30 دقيقة';
  static const bedtimeReminder = 'تذكير قبل موعد النوم بـ 30 دقيقة';
  static const bedtimeReminderNeedsTarget = 'حدّد موعد النوم المستهدف أولاً';

  static const trips = 'الرحلات';
  static const tracking = 'تتبع الرحلات تلقائياً';
  static const trackingNeedsLocation = 'يلزم السماح بالوصول إلى الموقع لتشغيل تتبع الرحلات';
  static const trackingHint = 'يسجّل رحلاتك بين أماكنك المعرّفة، ويمكن إيقافه في أي وقت';

  static const data = 'البيانات';
  static const export = 'تصدير بياناتي';
  static const exporting = 'جارٍ التصدير…';
  static String exported(String path) => 'تم حفظ الملف في:\n$path';
  static const exportFailed = 'تعذّر التصدير';

  static const account = 'الحساب';
  static const signedInAs = 'مسجّل الدخول باسم';
  static const signOut = 'تسجيل الخروج';
  static const signOutTitle = 'تسجيل الخروج';
  static String signOutWarnUnsynced(int n) => 'يوجد $n تغيير لم تتم مزامنته وسيُحذف من هذا الجهاز عند الخروج. هل تريد المتابعة؟';
  static const signOutWarn = 'ستُحذف البيانات المحلية من هذا الجهاز (تبقى نسختك في الحساب). هل تريد المتابعة؟';
  static const cancel = 'إلغاء';
  static const confirm = 'تأكيد';
  static const demo = 'وضع العرض: البيانات مؤقتة ولا يوجد تسجيل دخول';

  static const sync = 'المزامنة';
  static const lastSync = 'آخر مزامنة';
  static const never = 'لم تتم بعد';

  static const weekDays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد']; // ISO 1..7

  /// Aladhan calculation methods.
  static const Map<int, String> prayerMethods = {
    3: 'رابطة العالم الإسلامي',
    4: 'أم القرى (مكة)',
    5: 'الهيئة المصرية',
    2: 'أمريكا الشمالية (ISNA)',
    1: 'جامعة العلوم الإسلامية بكراتشي',
    8: 'منطقة الخليج',
    9: 'الكويت',
    10: 'قطر',
    11: 'سنغافورة',
    12: 'اتحاد المنظمات الإسلامية في فرنسا',
    13: 'رئاسة الشؤون الدينية التركية',
  };

  static const List<String> timezones = [
    'UTC', 'Asia/Riyadh', 'Asia/Dubai', 'Asia/Baghdad', 'Asia/Amman', 'Asia/Kuwait', 'Asia/Qatar', 'Africa/Cairo',
    'Africa/Casablanca', 'Africa/Algiers', 'Africa/Tunis', 'Europe/Istanbul', 'Europe/London', 'Europe/Paris',
    'Europe/Berlin', 'America/New_York',
  ];
}
