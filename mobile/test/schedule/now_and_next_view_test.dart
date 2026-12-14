// OWNER: Member 4. Texts of the now-and-next card (contract §8.1) and the block counter (§8.3).
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/day_blocks.dart';
import 'package:yawmi/features/schedule/engine/now_and_next.dart';
import 'package:yawmi/features/schedule/engine/prayer_blocks.dart';
import 'package:yawmi/features/schedule/now_and_next_view.dart';
import 'package:yawmi/shared/engine_types.dart';
import 'package:yawmi/shared/enums.dart';

NowAndNextView _view(NowCurrent current, {NowNext? next, NowSuggestion? suggestion}) =>
    nowAndNextView(NowAndNext(day: DateTime(2026, 11, 17), current: current, next: next, suggestion: suggestion));

DateTime _at(int h, int m) => DateTime(2026, 11, 17, h, m);

void main() {
  test('line 1 for each of the eight current types', () {
    final want = {
      'event': 'محاضرة',
      'prayer': 'الصلاة',
      'gap': 'وقت فراغ',
      'commute': 'في الطريق',
      'margin': 'هامش',
      'sleep': 'وقت النوم',
      'before_window': 'قبل بداية اليوم',
      'after_window': 'بعد نهاية اليوم',
    };
    for (final e in want.entries) {
      final title = e.key == 'event' ? 'محاضرة' : 'عنوان الكتلة';
      expect(_view(NowCurrent(e.key, title: title)).line1, e.value, reason: e.key);
    }
  });

  test('no next and no suggestion: the lines are absent', () {
    final v = _view(const NowCurrent('after_window'));
    expect(v.line2, isNull);
    expect(v.line3, isNull);
  });

  test('line 2 = title + time left, line 3 = free minutes + usable part', () {
    final v = _view(const NowCurrent('gap'),
        next: NowNext(title: 'محاضرة', start: _at(9, 0), minutesLeft: 90),
        suggestion: NowSuggestion(from: _at(7, 30), to: _at(9, 0), minutes: 89, usableMin: 80));
    expect(v.line2, 'التالي: محاضرة بعد 1 س 30 د');
    expect(v.line3, 'الوقت المتاح: 1 س 29 د، الصالح منه: 1 س 20 د');
  });

  test('a suggestion without a next block still shows', () {
    final v = _view(const NowCurrent('gap'), suggestion: NowSuggestion(from: _at(20, 0), to: _at(22, 0), minutes: 120, usableMin: 108));
    expect(v.line2, isNull);
    expect(v.line3, isNotNull);
  });

  test('refresh happens at the next full minute', () {
    expect(untilNextMinute(DateTime(2026, 11, 17, 8, 0, 0)), const Duration(minutes: 1));
    expect(untilNextMinute(DateTime(2026, 11, 17, 8, 0, 59, 500)), const Duration(milliseconds: 500));
  });

  test('generated prayer blocks are not counted, explicit prayer blocks are', () {
    final explicit = ResolvedBlock(title: 'صلاة الظهر', kind: BlockKind.prayer, start: _at(13, 30), end: _at(13, 45));
    final generated = GeneratedPrayerBlock(prayer: 'asr', title: 'صلاة العصر', start: _at(14, 32), end: _at(15, 5));
    expect(countedBlocks([explicit, generated]), 1);
    expect(countedBlocks([generated]), 0);
    expect(countedBlocks(const []), 0);
  });
}
