// OWNER: Manager (do not edit). Fixed startup order; each callee lives in a member-owned file.
import 'package:supabase_flutter/supabase_flutter.dart';
import 'env.dart';
import '../core/db/repo_bootstrap.dart';                    // Member 4
import '../core/notifications/notification_service.dart';   // Member 4
import '../core/sync/sync_engine.dart';                     // Member 4
import '../features/ideas/share_receiver.dart';             // Member 5
import '../features/trips/trip_tracker.dart';               // Member 5
import '../features/sleep/health_sleep_service.dart';       // Member 5
import '../features/places/geofence_service.dart';          // Member 5

Future<void> bootstrapApp() async {
  if (!kIsDemo) {
    await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
  }
  await bootstrapRepos();
  await initNotifications();
  startSyncEngine();
  await initShareReceiver();
  await initGeofences();
  await initTripTracking();
  await initHealthSleepSync();
}
