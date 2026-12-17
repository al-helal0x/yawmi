// OWNER: Manager. Judges the Dart twin of the phase-4 shared helpers against the vectors.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/shared/phase4.dart';

Map<String, dynamic> _vec(String name) => jsonDecode(File('../contracts/test_vectors/$name.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('defaults equal the ones printed in the vectors', () {
    final d = _vec('prayer_blocks')['defaults'] as Map<String, dynamic>;
    expect(jsonEncode(kDefaultPrayerSettings.toJson()), jsonEncode(d));
    expect(jsonEncode(_vec('prayer_calibration')['defaults']), jsonEncode(d));
  });
  test('merge per section; null gives the defaults', () {
    final m = mergedPrayerSettings({'venues': {'mosque_home': {'walk_min': 9}}, 'iqama_offset_min': {'fajr': 25}});
    expect(m.venues['mosque_home']!.walkMin, 9);
    expect(m.venues['mosque_home']!.prepMin, 5);
    expect(m.iqamaOffsetMin['fajr'], 25);
    expect(m.iqamaOffsetMin['dhuhr'], 20);
    expect(jsonEncode(mergedPrayerSettings(null).toJson()), jsonEncode(kDefaultPrayerSettings.toJson()));
  });
  test('venueFor: later overrides win, default mosque_home', () {
    final ps = mergedPrayerSettings({'venue_overrides': [
      {'days': [1], 'prayers': ['dhuhr', 'asr'], 'venue': 'mosque_campus'},
      {'days': [1], 'prayers': ['asr'], 'venue': 'mosque_travel'}]});
    expect(venueFor(1, 'dhuhr', ps), 'mosque_campus');
    expect(venueFor(1, 'asr', ps), 'mosque_travel');
    expect(venueFor(2, 'dhuhr', ps), 'mosque_home');
  });
  test('medianHalfUp rounds half up', () {
    expect(medianHalfUp([7, 8, 8, 9, 10, 12]), 9);
    expect(medianHalfUp([1, 2]), 2);
    expect(medianHalfUp([5]), 5);
  });
  test('kMinGapMin is 15', () => expect(kMinGapMin, 15));
}
