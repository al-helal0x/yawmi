// OWNER: Member 5
class JournalStrings {
  JournalStrings._();
  static const title = 'اليوميات';
  static const today = 'اليوم';
  static const writeToday = 'اكتب يومية اليوم';
  static const pickDate = 'اختيار يوم';
  static const emptyTitle = 'لا توجد يوميات بعد';
  static const emptyHint = 'سجّل يومك ومزاجك وطاقتك، وسترى الأنماط في التقارير';
  static const editorNew = 'يومية جديدة';
  static const editorEdit = 'تعديل اليومية';
  static const bodyHint = 'كيف كان يومك؟';
  static const mood = 'المزاج';
  static const energy = 'الطاقة';
  static const moods = ['😞', '🙁', '😐', '🙂', '😄'];
  static const energyLevels = ['منخفضة جداً', 'منخفضة', 'متوسطة', 'جيدة', 'عالية'];
  static const save = 'حفظ';
  static const saved = 'تم الحفظ';
  static const cancel = 'إلغاء';
  static const delete = 'حذف';
  static const deleteConfirm = 'حذف هذه اليومية؟';
  static const nothingToSave = 'اكتب شيئاً أو اختر المزاج أو سجّل صوتاً';

  // audio
  static const record = 'تسجيل صوتي';
  static const stopRecording = 'إيقاف التسجيل';
  static const recording = 'جارٍ التسجيل…';
  static const hasAudio = 'يوجد تسجيل صوتي';
  static const removeAudio = 'إزالة التسجيل';
  static const micDenied = 'لا يوجد إذن للميكروفون. فعّله من إعدادات الجهاز لتسجيل الصوت.';
  static const recordFailed = 'تعذّر بدء التسجيل على هذا الجهاز';
  static const audioLocalOnly = 'التسجيل محفوظ على الجهاز وسيُرفع عند توفر الاتصال';

  static const _days = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

  /// '2026-11-14' -> 'السبت 2026-11-14'
  static String dateLabel(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return '${_days[d.weekday - 1]} $iso';
  }
}
