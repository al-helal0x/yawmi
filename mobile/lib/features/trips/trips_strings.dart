// OWNER: Member 5
class TripsStrings {
  TripsStrings._();
  static const title = 'الرحلات';
  static const add = 'رحلة جديدة';
  static const edit = 'تعديل الرحلة';
  static const emptyTitle = 'لا توجد رحلات بعد';
  static const emptyHint = 'فعّل التتبّع التلقائي أو أضف رحلة يدوياً لتعرف كم تقضي في الطريق';
  static const tracking = 'تتبّع الرحلات تلقائياً';
  static const trackingHint = 'يعتمد على دخولك وخروجك من الأماكن المسجّلة ولا يحفظ مسارك. يستخدم الموقع في الخلفية وقد يزيد استهلاك البطارية.';
  static const trackingNeedsPlaces = 'سجّل بيتك وجامعتك في «الأماكن» ليعمل التتبّع.';
  static const averages = 'متوسط المدة لكل مسار';
  static const unknownPlace = 'غير محدد';
  static const fieldFrom = 'من';
  static const fieldTo = 'إلى';
  static const fieldStart = 'وقت الانطلاق';
  static const fieldDuration = 'المدة (بالدقائق)';
  static const fieldNotes = 'ملاحظات';
  static const save = 'حفظ';
  static const cancel = 'إلغاء';
  static const delete = 'حذف';
  static const deleteConfirm = 'حذف هذه الرحلة؟';
  static const durationInvalid = 'أدخل مدة صحيحة بالدقائق';
  static const auto = 'تلقائي';
  static const manual = 'يدوي';
  static String route(String from, String to) => '$from ← $to';
  static String avg(int min, int count) => '$min د · $count ${count == 1 ? 'رحلة' : 'رحلات'}';
  static String minutes(int m) => '$m د';
  // rule P: prefilled duration
  static const prefillFromRoutine = 'مقترحة من مدة روتين المواصلات المعروف (يمكنك تعديلها)';
  static String prefillFromTrips(int n) => 'مقترحة من متوسط آخر $n ${n == 1 ? 'رحلة' : 'رحلات'} (يمكنك تعديلها)';
  static String prefillFromBoth(int n) => 'مقترحة من الروتين وآخر $n ${n == 1 ? 'رحلة' : 'رحلات'} (يمكنك تعديلها)';
  // first-open consent
  static const consentTitle = 'تفعيل تتبّع الرحلات تلقائياً؟';
  static const consentBody =
      'يسجّل «يومي» رحلاتك تلقائياً عندما تغادر مكاناً مسجّلاً وتصل إلى آخر، ليحسب مدة طريقك ويقترحها عليك.\n\n'
      'يستخدم هذا موقعك في الخلفية وقد يزيد استهلاك البطارية. لا يحفظ مسارك، بل وقتي المغادرة والوصول فقط، ويمكنك إيقافه في أي وقت.\n\n'
      'لن يُفعَّل شيء دون موافقتك.';
  static const consentEnable = 'تفعيل';
  static const consentLater = 'ليس الآن';
}
