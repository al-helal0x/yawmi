// OWNER: Member 5. Prayer-linked idea reminders (remind_prayer / remind_offset_min / remind_date).
// The pure part (`ideaPrayerReminderAt`) is unit-tested; the rest talks to the prayer service + notifications and never throws.
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/prayer/prayer_service.dart';
import '../../shared/enums.dart';
import '../../shared/models/models.dart';
import '../../shared/repo.dart';
import 'idea_reminder_logic.dart';
import 'ideas_strings.dart';
import 'task_reminders.dart';
import 'task_strings.dart';

export 'idea_reminder_logic.dart';

String _notifId(String ideaId) => '$ideaId:prayer';

Future<UserSettings?> _settings() async {
  try {
    final all = await repoOf<UserSettings>().list();
    return all.isEmpty ? null : all.first;
  } catch (_) {
    return null;
  }
}

/// Resolves the reminder instant of [idea] with the real prayer times (null when it has no prayer reminder).
Future<DateTime?> resolveIdeaPrayerReminder(Idea idea) async {
  final p = idea.remindPrayer;
  final date = idea.remindDate;
  if (p == null || date == null) return null;
  try {
    final day = await prayerService.forDate(DateTime.parse(date), settings: await _settings());
    return ideaPrayerReminderAt(prayer: p, offsetMin: idea.remindOffsetMin, dateIso: date, day: day);
  } catch (_) {
    return null;
  }
}

// ------------------------------------------------------------------------- tasks with a moment

const String _kTaskIdsKey = 'task_reminder_ids_v1'; // "ideaId|notificationId" strings (what is scheduled now)

/// Lead times offered by the form; their ids are always cancelled too, even if the record was lost.
const List<int> _kKnownBefore = [0, 10, 60, 1440, 2880, 10080];

/// Cancels EVERY notification of a task: the recorded ones, the ones of the known lead times and the old single ids.
Future<void> cancelTaskReminders(String ideaId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final all = prefs.getStringList(_kTaskIdsKey) ?? <String>[];
    final mine = '$ideaId|';
    for (final e in all.where((e) => e.startsWith(mine))) {
      await cancelReminder(e.substring(mine.length));
    }
    await prefs.setStringList(_kTaskIdsKey, all.where((e) => !e.startsWith(mine)).toList());
  } catch (_) {}
  for (final b in _kKnownBefore) {
    await cancelReminder(taskNotifId(ideaId, b));
  }
  await cancelReminder(ideaId);
  await cancelReminder(_notifId(ideaId));
}

Future<int?> _prayerMinuteOf(Idea idea) async {
  final p = idea.remindPrayer;
  final date = idea.remindDate;
  if (p == null || date == null) return null;
  try {
    final day = await prayerService.forDate(DateTime.parse(date), settings: await _settings());
    return clockMinute(prayerClock(day, p));
  } catch (_) {
    return null;
  }
}

/// (Re)schedules the notifications of a task: one at the due moment and one per lead time (id `<idea id>:r<before_min>`).
/// Everything scheduled before is cancelled first, so a change REPLACES the schedule, and a task that is done,
/// archived, deleted or without a moment ends with nothing scheduled. Never throws.
Future<void> syncTaskReminders(Idea idea) async {
  try {
    await cancelTaskReminders(idea.id);
    final prayerMin = needsPrayerTimes(idea) ? await _prayerMinuteOf(idea) : null;
    final plan = planTaskReminders(idea, prayerMinute: prayerMin, now: DateTime.now());
    if (plan.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final all = prefs.getStringList(_kTaskIdsKey) ?? <String>[];
    for (final p in plan) {
      await scheduleReminder(
        id: p.id,
        title: p.beforeMin == 0 ? TaskStrings.notifDueTitle : TaskStrings.notifBeforeTitle(p.beforeMin),
        body: idea.title,
        at: p.at,
      );
      all.add('${idea.id}|${p.id}');
    }
    await prefs.setStringList(_kTaskIdsKey, all);
  } catch (_) {}
}

/// (Re)schedules — or cancels — the prayer-linked notification of one idea.
Future<void> syncIdeaPrayerReminder(Idea idea) async {
  // a task has its own schedule (moment + lead times); everything else keeps the single prayer-linked notification
  if (idea.kind == IdeaKind.task) return syncTaskReminders(idea);
  try {
    await cancelReminder(_notifId(idea.id));
    if (idea.deletedAt != null || idea.status == IdeaStatus.done || idea.status == IdeaStatus.archived) return;
    final at = await resolveIdeaPrayerReminder(idea);
    if (at == null) return;
    await scheduleReminder(id: _notifId(idea.id), title: IdeasStrings.reminderNotifTitle, body: idea.title, at: at);
  } catch (_) {}
}

/// Called at start-up: prayer times can change (new location/method/day), so every pending task schedule and
/// prayer-linked reminder is recomputed and rescheduled (same notification ids => replaced). Never throws.
Future<void> rescheduleIdeaReminders() async {
  try {
    final ideas = await repoOf<Idea>().list();
    // `list()` hides deleted rows: cancel what is still recorded for a task that is gone (deleted elsewhere).
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // the background isolate has its own cache
    final live = {for (final i in ideas) i.id};
    final gone = {for (final e in prefs.getStringList(_kTaskIdsKey) ?? const <String>[]) e.split('|').first}.difference(live);
    for (final id in gone) {
      await cancelTaskReminders(id);
    }
    for (final i in ideas) {
      if (i.kind == IdeaKind.task) {
        // open tasks are re-planned (prayer times can change); closed ones are cleaned
        await syncTaskReminders(i);
      } else if (i.remindPrayer != null && i.remindDate != null) {
        await syncIdeaPrayerReminder(i);
      }
    }
  } catch (_) {}
}
