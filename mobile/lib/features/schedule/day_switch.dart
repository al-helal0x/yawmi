// OWNER: Member 4. The day the tasks card shows: «اليوم» · «غداً» · «يوم آخر» (contracts/today_v2.md §4). Pure Dart.

/// Which part of the switch is highlighted.
enum DayTab { today, tomorrow, other }

/// The date of [d] without its time.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// [days] calendar days after the date of [d] (negative: before it).
DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

/// What the card remembers after [day] is chosen. Null means «اليوم», so that it follows the clock. A day before
/// today is never remembered.
DateTime? pickDay(DateTime day, DateTime now) {
  final date = dateOnly(day);
  return date.isAfter(dateOnly(now)) ? date : null;
}

/// The day on screen: [picked], or today when nothing is picked or [picked] is now in the past (after midnight).
DateTime shownDay(DateTime? picked, DateTime now) =>
    picked == null || picked.isBefore(dateOnly(now)) ? dateOnly(now) : picked;

/// «غداً» is highlighted whenever the shown day is tomorrow, however it was reached.
DayTab dayTabOf(DateTime day, DateTime now) {
  final date = dateOnly(day);
  if (date == dateOnly(now)) return DayTab.today;
  if (date == addDays(now, 1)) return DayTab.tomorrow;
  return DayTab.other;
}
