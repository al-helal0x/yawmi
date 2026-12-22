// OWNER: Member 5. Goals in pages: reading pace (contracts/phase4_field.md section 6, vector pages_pace.json).
// Integer arithmetic only (no round(), no decimal division). Pure Dart.
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import 'habit.dart' show habitItemOf, kHabitDays;

const String kGoalUnitMinutes = 'minutes';
const String kGoalUnitPages = 'pages';
const String kGoalUnitBoth = 'both';
const List<String> kGoalUnits = [kGoalUnitMinutes, kGoalUnitPages, kGoalUnitBoth];

/// The goal counts minutes (everything except a pages-only goal; an unknown value behaves like `minutes`).
bool goalUsesMinutes(Goal g) => g.unit != kGoalUnitPages;

/// The goal counts pages (`pages` or `both`).
bool goalUsesPages(Goal g) => g.unit == kGoalUnitPages || g.unit == kGoalUnitBoth;

/// The pace needs at least this many minutes in total.
const int kPaceMinMinutes = 30;

/// One done activity of a goal as the pace sees it.
class PaceSample {
  const PaceSample({required this.minutes, required this.pages});
  final int minutes;
  final int pages;
}

/// Tenths of a page per hour: floor((2*600*P + M) / (2*M)) from the total minutes M and total pages P of the samples
/// that have BOTH values > 0. Null when M < 30 or P = 0 (the pace does not exist, nothing is invented).
int? paceTenths(List<PaceSample> acts) {
  var m = 0, p = 0;
  for (final a in acts) {
    if (a.minutes <= 0 || a.pages <= 0) continue;
    m += a.minutes;
    p += a.pages;
  }
  if (m < kPaceMinMinutes || p == 0) return null;
  return (2 * 600 * p + m) ~/ (2 * m);
}

/// Pages that fit in a gap of [gapMin] minutes at [tenths] tenths of a page per hour: floor(gap * tenths / 600).
int pagesForGap(int gapMin, int tenths) {
  if (gapMin <= 0 || tenths <= 0) return 0;
  return gapMin * tenths ~/ 600;
}

/// The pace samples of one goal at [now]: its DONE, non-deleted activities of the last 28 days
/// (days_ago 0..28, local calendar days, same convention as the habit rule) with minutes and pages.
List<PaceSample> paceSamplesOfGoal(List<Activity> activities, String goalId, DateTime now) {
  final out = <PaceSample>[];
  for (final a in activities) {
    if (a.goalId != goalId || a.deletedAt != null || a.status != ActivityStatus.done) continue;
    final pages = a.pages;
    if (pages == null || pages <= 0 || a.durationMin <= 0) continue;
    final days = habitItemOf(a, now).daysAgo;
    if (days < 0 || days > kHabitDays) continue;
    out.add(PaceSample(minutes: a.durationMin, pages: pages));
  }
  return out;
}

/// Pace of one goal at [now] (null = unknown).
int? paceTenthsOfGoal(List<Activity> activities, String goalId, DateTime now) => paceTenths(paceSamplesOfGoal(activities, goalId, now));
