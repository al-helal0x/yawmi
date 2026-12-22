// OWNER: Member 4. shared_preferences storage of the measurement log (this phone only).
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_observation_log.dart';

class SharedPrefsObservationStore implements ObservationStore {
  @override
  Future<String?> read() async => (await SharedPreferences.getInstance()).getString(kPrayerObservationsPrefsKey);

  @override
  Future<void> write(String value) async {
    await (await SharedPreferences.getInstance()).setString(kPrayerObservationsPrefsKey, value);
  }
}

PrayerObservationLog openPrayerObservationLog() => PrayerObservationLog(SharedPrefsObservationStore());
