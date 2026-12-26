// OWNER: Member 4. The groups of /settings (contracts/navigation_ui.md §5): which fields each page writes, the
// one-line summaries of the list and the neutral location notice. No Flutter imports.
import 'dart:convert';

import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import 'settings_strings.dart';

enum SettingsGroup {
  account('account'),
  location('location'),
  day('day'),
  reminders('reminders'),
  appearance('appearance'),
  data('data');

  const SettingsGroup(this.slug);
  final String slug;
  String get path => '/settings/$slug';
}

/// The `user_settings` fields behind each page's "حفظ" button. Groups not listed have no such button.
const Map<SettingsGroup, List<String>> kGroupKeys = {
  SettingsGroup.account: ['display_name'],
  SettingsGroup.location: ['city', 'latitude', 'longitude', 'prayer_method', 'timezone'],
  SettingsGroup.day: [
    'week_start_day',
    'bedtime_after_isha_min',
    'safety_margin_pct',
    'trip_margin_min',
    'target_bedtime',
    'bedtime_prayer',
    'bedtime_offset_min',
    'bedtime_tolerance_min',
    'target_wake_time',
    'wake_prayer',
    'wake_offset_min',
    'wake_tolerance_min',
  ],
  SettingsGroup.appearance: ['theme'],
};

/// The partial patch of one page: its own fields out of everything the form knows.
Map<String, dynamic> patchForGroup(Map<String, dynamic> all, SettingsGroup group) =>
    {for (final k in kGroupKeys[group] ?? const <String>[]) k: all[k]};

/// Changes only when a field of this page changes, so that saving elsewhere does not throw away what is being typed.
String groupSignature(UserSettings s, SettingsGroup group) => jsonEncode(patchForGroup(s.toJson(), group));

/// UTC offset of an IANA zone at [now]; null when the zone is unknown.
Duration? zoneOffset(String zone, DateTime now) {
  if (zone == 'UTC') return Duration.zero;
  try {
    return tz.TZDateTime.from(now, _location(zone)).timeZoneOffset;
  } catch (_) {
    return null;
  }
}

tz.Location _location(String zone) {
  try {
    return tz.getLocation(zone);
  } catch (_) {
    tzdata.initializeTimeZones(); // normally done at startup by the notification service; not in tests
    return tz.getLocation(zone);
  }
}

/// The notice of the list and of /settings/location. It informs only, it changes nothing.
/// The device gives no IANA name without a new package, so the zones are compared by their offset now.
List<String> locationNotices(UserSettings? s, {required DateTime now, Duration? deviceOffset}) {
  final out = <String>[];
  if (s == null || s.latitude == null || s.longitude == null) out.add(SettingsStrings.noticeNoLocation);
  if (s != null) {
    final stored = zoneOffset(s.timezone, now);
    if (stored != null && stored != (deviceOffset ?? now.timeZoneOffset)) out.add(SettingsStrings.noticeZone);
  }
  return out;
}

String accountSummary(UserSettings s, String? email) {
  final parts = [
    if ((s.displayName ?? '').isNotEmpty) s.displayName!,
    if ((email ?? '').isNotEmpty) email!,
  ];
  return parts.isEmpty ? SettingsStrings.notSet : parts.join(' · ');
}

String locationSummary(UserSettings s) {
  final place = (s.city ?? '').isNotEmpty
      ? s.city!
      : (s.latitude != null && s.longitude != null ? '${s.latitude}, ${s.longitude}' : SettingsStrings.notSet);
  return [place, SettingsStrings.prayerMethods[s.prayerMethod] ?? '${s.prayerMethod}', s.timezone].join(' · ');
}

String daySummary(UserSettings s) {
  final anchor = s.bedtimePrayer;
  final bed = anchor != null ? anchor.labelAr : (s.targetBedtime ?? SettingsStrings.notSet);
  return [
    '${SettingsStrings.weekStartDay}: ${SettingsStrings.weekDays[s.weekStartDay - 1]}',
    '${SettingsStrings.marginShort} ${s.safetyMarginPct}%',
    '${SettingsStrings.sleep}: $bed',
  ].join(' · ');
}

String remindersSummary({required int reminders, required bool tracking, required bool fieldMode}) => [
      '${SettingsStrings.reminders}: $reminders',
      '${SettingsStrings.trackingShort}: ${tracking ? SettingsStrings.on : SettingsStrings.off}',
      '${SettingsStrings.fieldShort}: ${fieldMode ? SettingsStrings.on : SettingsStrings.off}',
    ].join(' · ');

String appearanceSummary(UserSettings s) => switch (s.theme) {
      ThemePref.light => SettingsStrings.themeLight,
      ThemePref.dark => SettingsStrings.themeDark,
      ThemePref.system => SettingsStrings.themeSystem,
    };
