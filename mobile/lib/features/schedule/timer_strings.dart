// OWNER: Member 4. Arabic strings of the timer (contracts/phase4_timer_habit.md §1). No blaming wording.
class TimerStrings {
  TimerStrings._();

  static const title = 'المؤقت';
  static const startTimer = 'ابدأ مؤقتاً';
  static const quickDone = 'إنجاز سريع';
  static const start = 'ابدأ';
  static const busy = 'يوجد مؤقت جارٍ';

  // modes
  static String wholeGap(int minutes) => 'الفراغ كله ($minutes دقيقة)';
  static const customMinutes = 'دقائق أحددها';
  static const minutesHint = 'عدد الدقائق';
  static String minutesRange(int min, int max) => 'أدخل رقماً بين $min و$max';
  static const pomodoro = 'بومودور 25';
  static const free = 'حرّ';
  static const freeSessionTitle = 'جلسة مؤقت';

  // running card
  static const focus = 'تركيز';
  static const rest = 'راحة';
  static String cycle(int n) => 'الدورة $n';
  static String remaining(String time) => 'المتبقي $time';
  static const planReached = 'بلغتَ المدة المخططة. يمكنك المتابعة أو الإيقاف متى شئت.';
  static const stopAndSave = 'إيقاف وتسجيل';
  static const cancel = 'إلغاء';
  static String saved(String duration) => 'سُجّل $duration';
  static const saveRetry = 'لم يكتمل الحفظ، حاول مرة أخرى';

  // an old session found when the app opens
  static String oldSession(String startedAt) => 'جلسة مؤقت بدأت $startedAt ولم تُوقَف';
  static const chooseEnd = 'اختر وقت انتهائها لتسجيلها، أو ألغِها';
  static const pickEnd = 'اختيار وقت الانتهاء';
  static const endOutOfRange = 'اختر وقتاً بين وقت البدء والآن';
}
