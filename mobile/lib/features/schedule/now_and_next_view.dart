// OWNER: Member 4. Which texts the now-and-next card shows (contracts/phase4_prayer.md §8.1). Pure Dart.
import 'engine/now_and_next.dart';
import 'schedule_prayer_strings.dart';
import 'schedule_strings.dart';

/// The three lines of the card; a null line is simply not shown.
class NowAndNextView {
  const NowAndNextView({this.line1, this.line2, this.line3});
  final String? line1;
  final String? line2;
  final String? line3;
}

String? _currentText(NowCurrent c) {
  switch (c.type) {
    case kNowEvent:
      return c.title;
    case kNowPrayer:
      return SchedulePrayerStrings.prayer;
    case kNowGap:
      return SchedulePrayerStrings.gap;
    case kNowCommute:
      return SchedulePrayerStrings.commute;
    case kNowMargin:
      return SchedulePrayerStrings.margin;
    case kNowSleep:
      return SchedulePrayerStrings.sleep;
    case kNowBeforeWindow:
      return SchedulePrayerStrings.beforeWindow;
    case kNowAfterWindow:
      return SchedulePrayerStrings.afterWindow;
  }
  return null;
}

NowAndNextView nowAndNextView(NowAndNext n) {
  final next = n.next;
  final free = n.suggestion;
  return NowAndNextView(
    line1: _currentText(n.current),
    line2: next == null ? null : SchedulePrayerStrings.next(next.title, ScheduleStrings.duration2(next.minutesLeft)),
    line3: free == null ? null : SchedulePrayerStrings.available(ScheduleStrings.duration2(free.minutes), ScheduleStrings.duration2(free.usableMin)),
  );
}

/// Time until the clock shows the next full minute (the card refreshes then).
Duration untilNextMinute(DateTime now) =>
    Duration(microseconds: Duration.microsecondsPerMinute - (now.second * Duration.microsecondsPerSecond + now.millisecond * 1000 + now.microsecond));
