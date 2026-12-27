// OWNER: Member 4. Registers one repo per entity.
//  * Demo (`kIsDemo`): InMemoryRepo, no database, no sync.
//  * Otherwise: SQLite (offline-first) + sync engine. If SQLite cannot be opened we fall back to memory
//    so the app still starts (data is then not persisted).
import 'package:flutter/foundation.dart';

import '../../app/env.dart';
import '../../shared/entity.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'local_database.dart';
import 'settings_gate.dart';
import 'sqlite_repo.dart';

/// The open database (null in Demo mode or if opening failed). Used by the sync engine and sign-out.
LocalDatabase? localDatabase;

void _register<T extends Entity>(String table, T Function(Map<String, dynamic>) fromJson, LocalDatabase? db) {
  RepoRegistry.register<T>(db == null ? InMemoryRepo<T>(fromJson) : SqliteRepo<T>(db, table, fromJson));
}

Future<void> bootstrapRepos() async {
  LocalDatabase? db;
  if (!kIsDemo) {
    try {
      db = await LocalDatabase.open();
    } catch (e) {
      debugPrint('bootstrapRepos: SQLite unavailable, using memory ($e)');
    }
  }
  localDatabase = db;

  _register<UserSettings>('user_settings', UserSettings.fromJson, db);
  _register<Place>('places', Place.fromJson, db);
  _register<Goal>('goals', Goal.fromJson, db);
  _register<Routine>('routines', Routine.fromJson, db);
  _register<CalEvent>('events', CalEvent.fromJson, db);
  _register<Trip>('trips', Trip.fromJson, db);
  _register<SleepLog>('sleep_logs', SleepLog.fromJson, db);
  _register<Activity>('activities', Activity.fromJson, db);
  _register<JournalEntry>('journal_entries', JournalEntry.fromJson, db);
  _register<Idea>('ideas', Idea.fromJson, db);
  _register<PrayerDay>('prayer_cache', PrayerDay.fromJson, db);
  _register<QuranSegmentRow>('quran_segments', QuranSegmentRow.fromJson, db);
  _register<QuranTestRow>('quran_tests', QuranTestRow.fromJson, db);
  _register<Habit>('habits', Habit.fromJson, db);
  _register<HabitLog>('habit_logs', HabitLog.fromJson, db);
  _register<StepList>('step_lists', StepList.fromJson, db);
  _register<StepLog>('step_logs', StepLog.fromJson, db);

  try {
    await SettingsGate.init();
  } catch (e) {
    debugPrint('bootstrapRepos: settings gate failed ($e)');
  }
}
