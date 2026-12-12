// OWNER: Member 4. Phase 4 rule C against contracts/test_vectors/prayer_calibration.json.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/prayer/prayer_calibration.dart';

List<PrayerObservation> _walks(List<int> minutes) =>
    [for (final m in minutes) PrayerObservation(kind: 'walk', venue: 'mosque_home', minutes: m)];

void main() {
  final doc = jsonDecode(File('../contracts/test_vectors/prayer_calibration.json').readAsStringSync()) as Map<String, dynamic>;
  final observations = [
    for (final o in doc['observations'] as List) PrayerObservation.fromJson(Map<String, dynamic>.from(o as Map))
  ];

  test('shared vector: suggestions / unchanged / insufficient', () {
    expect(kMinObservations, doc['min_observations']);
    expect(suggestPrayerSettings(observations, null).toJson(), doc['expected']);
    expect(suggestPrayerSettings(observations, <String, dynamic>{}).toJson(), doc['expected']);
  });

  test('an even count rounds the median half UP in integers', () {
    final r = suggestPrayerSettings(_walks([8, 8, 8, 9, 9, 9]), null);
    expect(r.suggestions.single.median, 9);
  });

  test('out-of-range values are dropped BEFORE the minimum count', () {
    final r = suggestPrayerSettings(_walks([9, 9, 9, 9, 61, -1]), null);
    expect(r.insufficient.single.toJson(), {'group': 'mosque_home.walk_min', 'n': 4});
    expect(r.suggestions, isEmpty);
  });

  test('compares with the stored value, not with the default', () {
    final current = {
      'venues': {
        'mosque_home': {'walk_min': 9}
      }
    };
    final r = suggestPrayerSettings(_walks([9, 9, 9, 9, 9]), current);
    expect(r.suggestions, isEmpty);
    expect(r.unchanged.single.median, 9);
  });

  test('unknown kind / venue / prayer and no observations give nothing', () {
    final r = suggestPrayerSettings(const [
      PrayerObservation(kind: 'prep', venue: 'mosque_home', minutes: 5),
      PrayerObservation(kind: 'walk', venue: 'elsewhere', minutes: 5),
      PrayerObservation(kind: 'iqama', prayer: 'sunrise', minutes: 5),
    ], null);
    expect(r.toJson(), {'suggestions': [], 'unchanged': [], 'insufficient': []});
    expect(suggestPrayerSettings(const [], null).suggestions, isEmpty);
  });
}
