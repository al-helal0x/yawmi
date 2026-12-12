// OWNER: Member 5
class PlacesStrings {
  PlacesStrings._();
  static const title = 'الأماكن';
  static const add = 'مكان جديد';
  static const edit = 'تعديل المكان';
  static const emptyTitle = 'لا توجد أماكن بعد';
  static const emptyHint = 'أضف البيت والجامعة والمعهد ليحسب التطبيق وقت مواصلاتك تلقائياً';
  static const fieldName = 'اسم المكان';
  static const fieldKind = 'النوع';
  static const fieldRadius = 'نصف القطر';
  static const fieldNote = 'ملاحظة';
  static const fieldVenue = 'علامة المسجد';
  static const venueNone = 'بلا علامة';
  static const venueMosqueHome = 'مسجد الحي أو البيت';
  static const venueMosqueCampus = 'مسجد الجامعة أو العمل';
  static const venueMosqueTravel = 'مسجد في السفر';
  /// Arabic label of a stored `prayer_venue` value (null or unknown = no mark).
  static String venueLabel(String? v) {
    if (v == 'mosque_home') return venueMosqueHome;
    if (v == 'mosque_campus') return venueMosqueCampus;
    if (v == 'mosque_travel') return venueMosqueTravel;
    return venueNone;
  }
  static const fieldLat = 'خط العرض';
  static const fieldLng = 'خط الطول';
  static const useMyLocation = 'حدد موقعي الحالي';
  static const locating = 'جارٍ تحديد الموقع…';
  static const located = 'تم تحديد موقعك';
  static const locationFailed = 'تعذّر تحديد الموقع، حاول في مكان مكشوف أو أدخل الإحداثيات يدوياً';
  static const serviceOff = 'خدمة الموقع متوقفة. فعّلها من إعدادات الجهاز.';
  static const denied = 'لم يُمنح إذن الموقع. يمكنك إدخال الإحداثيات يدوياً.';
  static const deniedForever = 'إذن الموقع مرفوض نهائياً. فعّله من إعدادات التطبيق في الجهاز.';
  static const unsupported = 'تحديد الموقع غير متاح على هذا الجهاز. أدخل الإحداثيات يدوياً.';
  static const nameRequired = 'اسم المكان مطلوب';
  static const coordsInvalid = 'أدخل إحداثيات صحيحة أو اضغط «حدد موقعي الحالي»';
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const delete = 'حذف';
  static const deleteConfirm = 'حذف هذا المكان؟';
  static const mapOffline = 'الخريطة تحتاج اتصالاً بالإنترنت، لكن قائمة أماكنك تعمل دونه';
  static String radius(int m) => '$m م';

  // unknown place suggestion
  static const unknownTitle = 'ما اسم هذا المكان؟';
  static const unknownBody = 'أنت هنا منذ أكثر من 20 دقيقة. افتح «الأماكن» لتسميته.';
  static const unknownBanner = 'لاحظنا أنك مكثت في مكان غير مسجّل';
  static const unknownAction = 'سمِّ هذا المكان';
  static const unknownDismiss = 'تجاهل';
}
