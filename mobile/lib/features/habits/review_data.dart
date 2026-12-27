// OWNER: Member 5 (round M). The two writes of the weekly review. No widgets.
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import '../journal/journal_providers.dart';

Future<void> _lastMood = Future<void>.value();

/// Stores [mood] on the entry of [date], creating it if there is none. The text is not touched.
/// Writes run one after another, so quick taps never create two entries.
Future<void> saveDayMood(String date, int mood) {
  Future<void> write() async {
    final repo = repoOf<JournalEntry>();
    final entry = entryForDate(await repo.list(), date) ?? JournalEntry.create(entryDate: date);
    await repo.upsert(entry.copyWithJson({'mood': mood}));
  }

  // A failed earlier write was already reported to its caller.
  final run = _lastMood.catchError((Object _) {}).then((_) => write());
  _lastMood = run;
  return run;
}

/// «خفّضها إلى N»: the habit becomes [times] per week.
Future<void> lowerHabit(Habit habit, int times) =>
    repoOf<Habit>().upsert(habit.copyWithJson({'freq': 'weekly', 'weekly_count': times, 'days_mask': 0}));
