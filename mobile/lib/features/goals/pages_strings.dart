// OWNER: Member 5. Wording of goals in pages (neutral: no blame, no pressure).
class PagesStrings {
  PagesStrings._();
  static const fieldUnit = 'وحدة الهدف';
  static const unitMinutes = 'دقائق';
  static const unitPages = 'صفحات';
  static const unitBoth = 'الاثنان';
  static const fieldTargetPages = 'الهدف الأسبوعي (بالصفحات)';
  static const pagesShort = 'صفحة';
  static const fieldPagesOptional = 'الصفحات (اختياري)';
  static const pagesInvalid = 'أدخل عدد صفحات صحيحاً (من 1 إلى 9999) أو اتركه فارغاً';
  static const logPagesHint = 'صفحات (اختياري)';

  static String unitLabel(String unit) {
    if (unit == 'pages') return unitPages;
    if (unit == 'both') return unitBoth;
    return unitMinutes;
  }

  static String progressPages(int done, int target) => '$done / $target صفحة';
  static String remainingPages(int n) => 'متبقٍ $n صفحة';
  static String todayPages(int n) => '$n صفحة';
  static String todayPagesOnly(int n) => 'اليوم: $n صفحة';
  static String loggedPages(int n) => 'سُجّل +$n صفحة';
  static String pagesOf(int n) => '$n صفحة';

  /// «≈ 15 صفحة» in a gap suggestion.
  static String approxPages(int n) => '≈ $n صفحة';

  /// Reason of a suggestion for a goal counted only in pages.
  static String reasonPages(int remaining, String what) => 'متبقٍ لك $remaining صفحة من $what هذا الأسبوع';

  /// Appends the pages estimate to a suggestion reason.
  static String withApprox(String reason, int pages) => '$reason — ${approxPages(pages)}';
}
