// OWNER: Member 5. Arabic texts of the dashboard (insight templates follow contracts/dashboard_spec.md literally).
class StatsStrings {
  StatsStrings._();
  static const title = 'لوحة المعلومات';
  static const prevWeek = 'الأسبوع السابق';
  static const nextWeek = 'الأسبوع التالي';
  static const thisWeek = 'هذا الأسبوع';

  // KPI
  static const kpiInvested = 'وقت مستثمر';
  static const kpiSleep = 'التزام النوم';
  static const kpiGoals = 'إنجاز الأهداف';
  static const kpiCommute = 'ساعات المواصلات';
  static const kpiNoData = '—';
  static const kpiSetBedtime = 'حدّد موعد نومك';
  static const vsPrev = 'عن الأسبوع السابق';
  static const points = 'نقطة';

  // time distribution
  static const timeTitle = 'توزيع الوقت';
  static const timeCaption = 'ساعات الأسبوع بحسب النوع';
  static const ledgerCaption = 'كل دقيقة من نافذة يومك (من الاستيقاظ إلى النوم) في حساب واحد';
  static const marginLabel = 'هوامش الرحلات';
  static const crumbsLabel = 'فتات (أقل من 15 د)';
  static const freeLabel = 'فراغ';
  static const timeEmpty = 'أضف روتينك الأسبوعي ليظهر توزيع وقتك هنا.';
  static const hoursUnit = 'س';

  // goals in pages
  static String pagesOf(int done, int target) => '$done / $target صفحة';

  // load problem (neutral wording, always with a way to try again)
  static const loadProblem = 'لم نتمكن من عرض لوحة المعلومات الآن. جرّب مرة أخرى بعد قليل.';
  static const retry = 'إعادة المحاولة';

  // daily
  static const dailyTitle = 'الإنجاز اليومي';
  static const dailyCaption = 'دقائق المنجز لكل يوم بحسب المجال';
  static const dailyEmpty = 'سجّل إنجازاتك من «الأهداف» لتظهر هنا.';

  // goals
  static const goalsTitle = 'تقدّم الأهداف';
  static const goalsCaption = 'الخط الرفيع = المتوقع إلى اليوم';
  static const goalsEmpty = 'أضف هدفاً أسبوعياً لتتابع تقدمه.';

  // sleep
  static const sleepTitle = 'التزام موعد النوم';
  static const sleepCaption = 'وقت النوم الفعلي لآخر 14 ليلة';
  static const sleepEmpty = 'سجّل نومك لعدة ليالٍ لترى التزامك بالموعد.';
  static const sleepSetTarget = 'حدّد موعد نومك';
  static const sleepSetTargetHint = 'لن نحسب التزامك قبل تحديد موعد النوم المستهدف في الإعدادات.';

  // insights
  static const insightsTitle = 'رؤى ذكية';
  static const insightsEmpty = 'ابدأ بتسجيل نشاطك ونومك لتظهر لك رؤى هنا.';
  static String insightLate(int missed, int tracked, int avgLate) =>
      'تأخرتَ عن موعد نومك في $missed من $tracked ليالٍ، بمتوسط $avgLate دقيقة.';
  static String insightStreak(int streak) => 'التزمتَ بموعد نومك $streak ليالٍ متتالية. استمر!';
  static String insightGoalBehind(String goal, int pct) => 'هدف «$goal» متأخر: أنجزتَ $pct% والأسبوع يوشك على الانتهاء.';
  static String insightBestDay(String day, int min) => 'أفضل أيامك إنجازاً هو $day ($min دقيقة).';
  static String insightFree(int hours) => 'لديك حوالي $hours ساعات فراغ لم تُسجّل لها نشاطاً هذا الأسبوع.';
  static String insightInbox(int n) => 'لديك $n فكرة في الوارد؛ خصص 10 دقائق لفرزها.';
  static String insightCommute(int pct) => 'زادت مواصلاتك $pct% عن الأسبوع الماضي.';

  static const weekdays = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  static const minutesUnit = 'د';
  static String minutes(int m) => '$m د';
  static String hoursOf(double h) => '${h.toStringAsFixed(h == h.roundToDouble() ? 0 : 1)} $hoursUnit';
  static const weekdaysShort = ['إث', 'ثل', 'أر', 'خم', 'جم', 'سب', 'أح'];
}
