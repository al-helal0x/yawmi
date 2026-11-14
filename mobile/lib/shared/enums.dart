// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.

enum BlockKind {
  university('university', 'جامعة'),
  course('course', 'كورس'),
  commute('commute', 'مواصلات'),
  prayer('prayer', 'صلاة'),
  sleep('sleep', 'نوم'),
  free('free', 'فراغ'),
  work('work', 'عمل'),
  other('other', 'أخرى');
  const BlockKind(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static BlockKind fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum StartMode {
  fixed('fixed', 'fixed'),
  prayerRelative('prayer_relative', 'prayer_relative'),
  afterPrevious('after_previous', 'after_previous');
  const StartMode(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static StartMode fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum EndMode {
  fixed('fixed', 'fixed'),
  prayerRelative('prayer_relative', 'prayer_relative'),
  duration('duration', 'duration');
  const EndMode(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static EndMode fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum PrayerName {
  fajr('fajr', 'الفجر'),
  sunrise('sunrise', 'الشروق'),
  dhuhr('dhuhr', 'الظهر'),
  asr('asr', 'العصر'),
  maghrib('maghrib', 'المغرب'),
  isha('isha', 'العشاء');
  const PrayerName(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static PrayerName fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum PlaceKind {
  home('home', 'البيت'),
  university('university', 'الجامعة'),
  institute('institute', 'المعهد'),
  work('work', 'العمل'),
  other('other', 'أخرى');
  const PlaceKind(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static PlaceKind fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum EventStatus {
  planned('planned', 'مخطط'),
  done('done', 'منجز'),
  skipped('skipped', 'متخطى');
  const EventStatus(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static EventStatus fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum GoalDomain {
  reading('reading', 'قراءة'),
  skill('skill', 'مهارة'),
  quran('quran', 'قرآن'),
  study('study', 'دراسة'),
  course('course', 'كورس'),
  other('other', 'أخرى');
  const GoalDomain(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static GoalDomain fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum ActivityStatus {
  planned('planned', 'مخطط'),
  done('done', 'منجز'),
  postponed('postponed', 'مؤجل');
  const ActivityStatus(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static ActivityStatus fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum IdeaKind {
  project('project', 'مشروع'),
  book('book', 'كتاب'),
  plan('plan', 'خطة'),
  skill('skill', 'مهارة'),
  task('task', 'مهمة'),
  other('other', 'أخرى');
  const IdeaKind(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static IdeaKind fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum IdeaStatus {
  inbox('inbox', 'وارد'),
  active('active', 'قيد العمل'),
  done('done', 'منجز'),
  archived('archived', 'مؤرشف');
  const IdeaStatus(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static IdeaStatus fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum IdeaSource {
  typed('typed', 'typed'),
  voice('voice', 'voice'),
  share('share', 'share');
  const IdeaSource(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static IdeaSource fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum TripSource {
  auto('auto', 'auto'),
  manual('manual', 'manual');
  const TripSource(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static TripSource fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum SleepSource {
  watch('watch', 'watch'),
  manual('manual', 'manual');
  const SleepSource(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static SleepSource fromWire(String s) => values.firstWhere((e) => e.wire == s);
}

enum ThemePref {
  light('light', 'light'),
  dark('dark', 'dark'),
  system('system', 'system');
  const ThemePref(this.wire, this.labelAr);
  final String wire;
  final String labelAr;
  static ThemePref fromWire(String s) => values.firstWhere((e) => e.wire == s);
}
