// OWNER: Member 4. contracts/navigation_ui.md §3: "بقية اليوم".
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/schedule/today_view_logic.dart';

typedef Span = ({DateTime start, DateTime end});

Span span(int from, int to) => (start: DateTime(2026, 12, 26, from), end: DateTime(2026, 12, 26, to));

void main() {
  final day = [for (var h = 8; h < 16; h++) span(h, h + 1)];
  List<int> hours(int h, int m) => [
        for (final s in restOfDay<Span>(day, DateTime(2026, 12, 26, h, m), startOf: (s) => s.start, endOf: (s) => s.end)) s.start.hour,
      ];

  test('the current item and three after it', () {
    expect(hours(9, 30), [9, 10, 11, 12]);
    expect(hours(9, 0), [9, 10, 11, 12]); // an item that ends now is over
  });

  test('before the day starts: the next three', () {
    expect(hours(6, 0), [8, 9, 10]);
  });

  test('near the end of the day: what is left', () {
    expect(hours(14, 30), [14, 15]);
    expect(hours(17, 0), <int>[]);
  });

  test('the ward does not need anything while the feature is off', () {
    expect(wardNeedsYou(null), isFalse);
  });
}
