// OWNER: Member 4. Arabic strings of the "الصلاة" settings section (contracts/phase4_prayer.md §8.2).
class SettingsPrayerStrings {
  SettingsPrayerStrings._();
  static const section = 'الصلاة';
  static const enable = 'تفعيل كتل الصلاة';
  static const enableHint = 'تظهر كتل الصلاة في جدول اليوم وتُخصم من وقت الفراغ';
  static const offNote = 'إيقاف التفعيل يمحو قيم الصلاة التي أدخلتها.';
  static const offConfirm = 'تأكيد الإيقاف';
  static const cancel = 'إلغاء';
  static const save = 'حفظ إعدادات الصلاة';
  static const saved = 'تم الحفظ';
  static const saveRetry = 'لم يكتمل الحفظ، حاول مرة أخرى';

  static const venuesTitle = 'أوقات كل مكان';
  static const iqamaTitle = 'الإقامة وتفعيل الصلوات';
  static const jumuahTitle = 'الجمعة';
  static const overridesTitle = 'تعديلات المكان';
  static const overridesHint = 'المكان المعتاد هو مسجد الحي. عند تعارض تعديلين يُعتمد الأسفل في القائمة.';
  static const overrideDays = 'الأيام';
  static const overridePrayers = 'الصلوات';
  static const overrideVenue = 'المكان';
  static const overrideAdd = 'إضافة تعديل';
  static const overrideRemove = 'إزالة التعديل';
  static const overrideIncomplete = 'اختر يوماً وصلاة على الأقل في كل تعديل';

  static const prep = 'التجهّز (دقيقة)';
  static const walk = 'المشي (دقيقة)';
  static const prayerLength = 'الصلاة (دقيقة)';
  static const back = 'العودة (دقيقة)';
  static const iqama = 'الإقامة بعد الأذان (دقيقة)';
  static String iqamaOf(String prayer) => 'إقامة $prayer (دقيقة)';
  static String enablePrayer(String prayer) => 'كتلة $prayer';

  static const venueNames = {
    'mosque_home': 'مسجد الحي أو البيت',
    'mosque_campus': 'مسجد الجامعة أو العمل',
    'mosque_travel': 'مسجد في السفر',
    'home': 'الصلاة في البيت',
  };

  /// Neutral hint under a field whose entry was not accepted.
  static String range(int min, int max) => 'أدخل رقماً بين $min و$max';
}
