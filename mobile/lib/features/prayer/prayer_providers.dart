// OWNER: Member 4. Riverpod providers for prayer times.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/prayer_service.dart';
import '../../shared/models/models.dart';
import '../settings/settings_providers.dart';

/// Prayer times of `iso` ('YYYY-MM-DD'). Never fails: falls back to approximate static times.
final prayerDayProvider = FutureProvider.family<PrayerDay, String>((ref, iso) {
  final settings = ref.watch(effectiveSettingsProvider);
  return prayerService.forDate(DateTime.parse(iso), settings: settings);
});
