// OWNER: Member 5. All UI text for the ideas feature (Arabic).
class IdeasStrings {
  IdeasStrings._();
  static const title = 'الأفكار';
  static const searchHint = 'ابحث في الأفكار';
  static const filterAll = 'الكل';
  static const emptyTitle = 'لا توجد أفكار بعد';
  static const emptyHint = 'دوّن أي فكرة تخطر ببالك قبل أن تضيع';
  static const emptyAction = 'إضافة فكرة';
  static const emptyFiltered = 'لا نتائج مطابقة';
  static const pin = 'تثبيت';
  static const unpin = 'إلغاء التثبيت';

  // quick capture
  static const captureTitle = 'فكرة سريعة';
  static const captureHint = 'اكتب فكرتك…';
  static const captureSave = 'حفظ';
  static const captureDone = 'تم';
  static const captureSaved = 'حُفظت الفكرة';
  static const captureSavedCount = 'حُفظت ✓';
  static const captureFailed = 'تعذّر الحفظ، حاول مرة أخرى';
  static const micStart = 'إملاء صوتي';
  static const micStop = 'إيقاف الإملاء';
  static const micListening = 'أستمع إليك…';
  static const micUnavailable = 'الإملاء الصوتي غير متاح. تأكد من منح إذن الميكروفون والتعرف على الكلام.';

  // share
  static const shareSavedTitle = 'يومي';
  static const shareSavedBody = 'حُفظت الفكرة';

  // detail
  static const detailTitle = 'تفاصيل الفكرة';
  static const notFound = 'الفكرة غير موجودة';
  static const fieldTitle = 'العنوان';
  static const fieldBody = 'التفاصيل';
  static const fieldTags = 'وسوم (مفصولة بفاصلة)';
  static const fieldKind = 'النوع';
  static const fieldStatus = 'الحالة';
  static const fieldPriority = 'الأولوية';
  static const fieldLink = 'الرابط';
  static const priorities = ['عادية', 'متوسطة', 'عالية', 'عاجلة'];
  static const save = 'حفظ';
  static const saved = 'تم الحفظ';
  static const delete = 'حذف';
  static const deleteConfirm = 'حذف هذه الفكرة؟';
  static const cancel = 'إلغاء';
  static const confirm = 'تأكيد';
  static const titleRequired = 'العنوان مطلوب';

  // reminder
  static const reminder = 'تذكير';
  static const reminderNone = 'بلا تذكير';
  static const reminderSet = 'تعيين تذكير';
  static const reminderClear = 'إزالة التذكير';
  static const reminderNotifTitle = 'تذكير بفكرة';
  static const reminderPast = 'اختر وقتاً في المستقبل';

  // convert
  static const convert = 'تحويل إلى هدف';
  static const convertTarget = 'الهدف الأسبوعي (بالدقائق)';
  static const convertDone = 'تم إنشاء الهدف';

  // prayer-linked reminder (phase 2)
  static const prayerReminder = 'تذكير مرتبط بالصلاة';
  static const prayerReminderHint = 'يتحرك التذكير مع أوقات الصلاة تلقائياً';
  static const prayerOffset = 'الإزاحة';
  static const offsetMinus = 'أقل بخمس دقائق';
  static const offsetPlus = 'أكثر بخمس دقائق';
  static const minutesUnit = 'د';
  static const prayerDate = 'تاريخ التذكير';
  static const prayerResult = 'الوقت الناتج';
  static const taskKind = 'مهمة';

  // tasks (phase 3b)
  static const tasksTitle = 'المهام';
  static const tasksAddHint = 'أضف مهمة…';
  static const tasksAdd = 'إضافة';
  static const tasksEmptyTitle = 'لا توجد مهام';
  static const tasksEmptyHint = 'اكتب عنوان المهمة في الحقل أدناه وأضفها بضغطة';
  static const tasksNoneOpen = 'كل المهام منجزة ✓';
  static const tasksDone = 'المنجزة';
  static const taskUrgent = 'مستعجلة';
  static const taskNotUrgent = 'إلغاء الاستعجال';
  static const taskSetDue = 'تحديد موعد';
  static const taskDue = 'موعد المهمة';
  static const taskNoDue = 'بلا موعد';
  static const taskClearDue = 'إزالة الموعد';
  static const showTasks = 'إظهار المهام';
  static const openTasksScreen = 'المهام';
  static String tasksDoneCount(int n) => 'المنجزة ($n)';
}
