// OWNER: Member 5. Wording of tasks with a moment, reminders before it and groups (neutral: no blame, no pressure).
class TaskStrings {
  TaskStrings._();

  // form
  static const formTitle = 'موعد المهمة وتذكيرها';
  static const when = 'متى؟';
  static const whenNone = 'بدون';
  static const whenPrayer = 'بعد صلاة…';
  static const whenAt = 'وقت محدد';
  static const whenDate = 'تاريخ فقط';
  static const prayerOffset = 'بعد الصلاة بـ (دقائق)';
  static const pickDate = 'اختر التاريخ';
  static const pickTime = 'اختر التاريخ والوقت';
  static const remindBefore = 'ذكّرني قبل';
  static const remindBeforeMax = 'الحد الأقصى خمسة تذكيرات';
  static const group = 'مجموعة';
  static const groupHint = 'مثلاً: مشتريات';
  static const save = 'حفظ';
  static const editMoment = 'الموعد والتذكير';
  static const options = 'خيارات المهمة';
  static const momentIncomplete = 'اختر التاريخ أو الوقت أولاً';

  // many tasks
  static const addMany = 'أضف عدة مهام';
  static const manyHint = 'اكتب كل مهمة في سطر';
  static const manyCreate = 'إنشاء المهام';
  static String created(int n) => n == 1 ? 'أُضيفت مهمة واحدة' : 'أُضيفت $n مهام';

  // list
  static const ungrouped = 'بدون مجموعة';
  static String groupCount(int n) => '($n)';

  // notification
  static const notifDueTitle = 'موعد مهمة';
  static String notifBeforeTitle(int beforeMin) => 'مهمة ${beforeLabel(beforeMin)}';

  // permission (explained once, neutral)
  static const exactTitle = 'تذكيرات في وقتها بالضبط';
  static const exactBody = 'لكي يصلك تذكير المهمة في دقيقته حتى والتطبيق مغلق، يحتاج التطبيق إلى إذن «المنبّهات والتذكيرات». '
      'يمكنك تغيير ذلك لاحقاً من إعدادات الهاتف.';
  static const exactContinue = 'متابعة';
  static const exactLater = 'ليس الآن';

  /// «بعد ساعة» / «بعد 10 دقائق» / «بعد يومان»… the lead time as a short phrase ("قبل" is read from the task's side).
  static String beforeLabel(int min) {
    if (min <= 0) return 'الآن';
    if (min % 10080 == 0) return 'بعد ${_unit(min ~/ 10080, 'أسبوع', 'أسبوعين', 'أسابيع', 'أسبوعاً')}';
    if (min % 1440 == 0) return 'بعد ${_unit(min ~/ 1440, 'يوم', 'يومين', 'أيام', 'يوماً')}';
    if (min % 60 == 0) return 'بعد ${_unit(min ~/ 60, 'ساعة', 'ساعتين', 'ساعات', 'ساعة')}';
    return 'بعد ${_unit(min, 'دقيقة', 'دقيقتين', 'دقائق', 'دقيقة')}';
  }

  /// Chip label of a preset lead time: «10 د» «ساعة» «يوم» «يومان» «أسبوع».
  static String presetLabel(int min) {
    if (min == 10) return '10 د';
    if (min == 60) return 'ساعة';
    if (min == 1440) return 'يوم';
    if (min == 2880) return 'يومان';
    if (min == 10080) return 'أسبوع';
    return '$min د';
  }

  static String _unit(int n, String one, String two, String few, String many) {
    if (n == 1) return one;
    if (n == 2) return two;
    if (n >= 3 && n <= 10) return '$n $few';
    return '$n $many';
  }
}
