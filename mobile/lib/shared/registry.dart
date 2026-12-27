// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.
import 'entity.dart';
import 'models/models.dart';

const kSyncTables = ['user_settings', 'places', 'goals', 'routines', 'events', 'trips', 'sleep_logs', 'activities', 'journal_entries', 'ideas', 'prayer_cache', 'quran_segments', 'quran_tests', 'habits', 'habit_logs', 'step_lists', 'step_logs'];

/// table name -> fromJson. Used by the sync engine and repo bootstrap.
final Map<String, Entity Function(Map<String, dynamic>)> kEntityFactories = {
  'user_settings': UserSettings.fromJson,
  'places': Place.fromJson,
  'goals': Goal.fromJson,
  'routines': Routine.fromJson,
  'events': CalEvent.fromJson,
  'trips': Trip.fromJson,
  'sleep_logs': SleepLog.fromJson,
  'activities': Activity.fromJson,
  'journal_entries': JournalEntry.fromJson,
  'ideas': Idea.fromJson,
  'prayer_cache': PrayerDay.fromJson,
  'quran_segments': QuranSegmentRow.fromJson,
  'quran_tests': QuranTestRow.fromJson,
  'habits': Habit.fromJson,
  'habit_logs': HabitLog.fromJson,
  'step_lists': StepList.fromJson,
  'step_logs': StepLog.fromJson,
};
