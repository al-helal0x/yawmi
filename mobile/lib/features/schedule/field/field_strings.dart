// OWNER: Member 4. Arabic strings of field mode (contracts/phase4_field.md §4, §5, §8, §10). No blaming wording.
class FieldStrings {
  FieldStrings._();

  // questions
  static const askWake = 'هل استيقظتَ؟';
  static String askDepart(String prayer) => 'هل ذهبتَ إلى $prayer؟';
  static const askDone = 'هل انتهيتَ؟';
  static const askDoneHint = 'أي عدتَ إلى نشاطك';
  static String askBlock(String title) => 'ماذا فعلتَ في «$title»؟';

  // answers
  static const now = 'الآن';
  static String minutesBefore(int n) => 'قبل $n دقيقة';
  static const atTime = 'وقت أحدده';
  static const prayedAtHome = 'صليتُ في البيت';
  static const skip = 'تخطَّ';
  static const planned = 'ما خُطِّط له';
  static const other = 'شيء آخر موجود';
  static const outside = 'شيء خارج الروتينات';
  static String atPlannedEnd(String hhmm) => 'عند الانتهاء المخطَّط ($hhmm)';
  static const endQuestion = 'متى انتهيتَ؟';
  static const confirm = 'تأكيد';
  static const back = 'رجوع';

  // the "other" list
  static const pickGoal = 'أهداف';
  static const pickRoutine = 'روتينات';
  static const pickTask = 'مهام';
  static const pickNothing = 'لا يوجد ما يُختار';

  // "outside every routine"
  static const outsideTitle = 'اسم النشاط';
  static const outsideDomain = 'النوع';
  static const save = 'حفظ';
  static const addAsRoutine = 'أضيفه روتيناً؟';
  static const yes = 'نعم';
  static const no = 'لا';

  // the time stepper
  static String stepMinutes(int n) => n > 0 ? '+$n' : '$n';

  // missed list and tasks of the moment
  static const missed = 'ما فات';
  static String missedEntry(String title, String end) => '$title · انتهت $end';
  static const tasksOfMoment = 'مهام هذه الفترة';
  static String moreTasks(int n) => 'و $n أخرى';

  // feedback
  static const saved = 'تم التسجيل';
  static const saveRetry = 'لم يكتمل الحفظ، حاول مرة أخرى';

  // settings
  static const fieldMode = 'الوضع الميداني';
  static const fieldModeHint = 'يسألك التطبيق في بطاقة «الآن والتالي» عمّا حدث فعلاً، ليتعلّم من الواقع ويعيد حساب الفراغات. بلا إشعارات.';
}
