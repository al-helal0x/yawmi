// OWNER: Member 4. contracts/navigation_ui.md §5: saving a settings page writes its own fields only.
import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/settings/settings_groups.dart';
import 'package:yawmi/features/settings/settings_strings.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

void main() {
  final stored = UserSettings.create(
    displayName: 'a',
    timezone: 'Asia/Riyadh',
    city: 'b',
    latitude: 1.5,
    longitude: 2.5,
    prayerMethod: 4,
    theme: ThemePref.dark,
    weekStartDay: 7,
    bedtimeAfterIshaMin: 100,
    safetyMarginPct: 20,
    targetBedtime: '22:00',
    targetWakeTime: '05:00',
    tripMarginMin: 25,
    fieldMode: true,
  );

  /// What a form would hold after every field was edited.
  final edited = <String, dynamic>{
    'display_name': 'x',
    'city': 'y',
    'latitude': 10.0,
    'longitude': 20.0,
    'prayer_method': 5,
    'timezone': 'Africa/Cairo',
    'week_start_day': 1,
    'bedtime_after_isha_min': 60,
    'safety_margin_pct': 5,
    'trip_margin_min': 10,
    'target_bedtime': '23:30',
    'bedtime_prayer': 'isha',
    'bedtime_offset_min': 30,
    'bedtime_tolerance_min': 45,
    'target_wake_time': '06:00',
    'wake_prayer': 'fajr',
    'wake_offset_min': -10,
    'wake_tolerance_min': 50,
    'theme': 'light',
  };

  test('each page writes exactly its own fields and leaves every other one', () {
    for (final group in kGroupKeys.keys) {
      final patch = patchForGroup(edited, group);
      expect(patch.keys.toSet(), kGroupKeys[group]!.toSet(), reason: group.slug);
      final before = stored.toJson();
      final after = stored.copyWithJson(patch).toJson();
      for (final k in before.keys) {
        expect(after[k], patch.containsKey(k) ? edited[k] : before[k], reason: '${group.slug}: $k');
      }
    }
  });

  test('no field belongs to two pages, and none of the form is left out', () {
    final all = [for (final keys in kGroupKeys.values) ...keys];
    expect(all.length, all.toSet().length);
    expect(all.toSet(), edited.keys.toSet());
  });

  test('a page signature ignores the fields of other pages', () {
    final other = stored.copyWithJson({'theme': 'light'});
    expect(groupSignature(other, SettingsGroup.day), groupSignature(stored, SettingsGroup.day));
    expect(groupSignature(other, SettingsGroup.appearance) == groupSignature(stored, SettingsGroup.appearance), isFalse);
  });

  test('location notice: empty location, or a zone with another offset than the device', () {
    final now = DateTime.utc(2026, 12, 26, 12);
    const riyadh = Duration(hours: 3);
    expect(locationNotices(stored, now: now, deviceOffset: riyadh), isEmpty);
    expect(locationNotices(stored, now: now, deviceOffset: const Duration(hours: 2)), [SettingsStrings.noticeZone]);
    expect(locationNotices(null, now: now, deviceOffset: riyadh), [SettingsStrings.noticeNoLocation]);
    expect(locationNotices(stored.copyWithJson({'latitude': null}), now: now, deviceOffset: riyadh), [SettingsStrings.noticeNoLocation]);
  });
}
