// OWNER: Member 4. Riverpod providers + helpers for user settings.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'settings_strings.dart';

/// The stored settings row (null until onboarding is done).
final userSettingsProvider = StreamProvider<UserSettings?>((ref) {
  return repoOf<UserSettings>().watch().map((rows) => rows.isEmpty ? null : rows.first);
});

/// Placeholder used until the user has saved settings (so engines always get sane values).
final UserSettings kDefaultSettings = UserSettings(
  id: 'default-settings',
  userId: '',
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

/// Stored settings or the defaults — never null.
final effectiveSettingsProvider = Provider<UserSettings>((ref) => ref.watch(userSettingsProvider).valueOrNull ?? kDefaultSettings);

/// Creates or updates the single settings row. [patch] uses the JSON (snake_case) keys.
Future<UserSettings> saveSettings(Map<String, dynamic> patch) async {
  final repo = repoOf<UserSettings>();
  final existing = (await repo.list()).where((s) => s.deletedAt == null).toList();
  final base = existing.isNotEmpty ? existing.first : UserSettings.create();
  return repo.upsert(base.copyWithJson(patch));
}

/// Device-offset based guess of the IANA zone (only a convenient default for onboarding).
String guessTimezone([Duration? offset]) {
  final minutes = (offset ?? DateTime.now().timeZoneOffset).inMinutes;
  // Keys are int minutes: double keys are not allowed in const maps.
  const byMinutes = {0: 'UTC', 60: 'Europe/Paris', 120: 'Africa/Cairo', 180: 'Asia/Riyadh', 240: 'Asia/Dubai', -300: 'America/New_York'};
  final z = byMinutes[minutes];
  return z != null && SettingsStrings.timezones.contains(z) ? z : 'UTC';
}

/// Local (per-device) preferences kept in shared_preferences.
class LocalPrefs {
  LocalPrefs._();
  static const trackingKey = 'tracking_enabled'; // read by the trip tracker (Member 5)
  static const prayerRemindersKey = 'prayer_reminders_enabled';
  static const prepRemindersKey = 'prep_reminders_enabled';
  static const bedtimeReminderKey = 'bedtime_reminder_enabled'; // default off: needs a target bedtime

  static Future<bool> getBool(String key, {required bool fallback}) async {
    try {
      return (await SharedPreferences.getInstance()).getBool(key) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  static Future<void> setBool(String key, bool value) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(key, value);
    } catch (_) {}
  }
}
