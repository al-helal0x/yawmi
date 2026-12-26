// OWNER: Member 4. Local notifications (flutter_local_notifications + timezone).
//
// Everything here degrades silently: permission denied, emulator without the plugin, or exact alarms not allowed
// must never throw (the app has to keep starting). `scheduleReminder` takes an absolute instant, so the device
// time zone does not matter.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'notification_ids.dart';

export 'notification_ids.dart' show PlannedReminder, notificationIdFor, planBedtimeReminders, planBlockReminders, planPrayerReminders;

final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
bool _ready = false;
bool get notificationsReady => _ready;

const _kGroupsKey = 'scheduled_reminders_v1'; // json-less: "group|id" strings

Future<void> initNotifications({bool askPermission = true}) async {
  try {
    tzdata.initializeTimeZones();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
    );
    await _plugin.initialize(settings);
    _ready = true;
  } catch (e) {
    debugPrint('initNotifications: plugin unavailable ($e)');
    return;
  }
  if (!askPermission) return;
  // Permission requests are best-effort; a refusal just means no reminders are shown.
  try {
    await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  } catch (e) {
    debugPrint('notifications permission (android): $e');
  }
  try {
    await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, badge: true, sound: true);
  } catch (e) {
    debugPrint('notifications permission (ios): $e');
  }
}

const NotificationDetails _details = NotificationDetails(
  android: AndroidNotificationDetails(
    'yawmi_reminders',
    'تذكيرات يومي',
    channelDescription: 'تذكيرات الصلاة والمواعيد والأفكار',
    importance: Importance.high,
    priority: Priority.high,
  ),
  iOS: DarwinNotificationDetails(),
);

/// Schedules a one-off notification at [at] (ignored if it is in the past or notifications are unavailable).
/// Scheduling the same [id] again replaces the previous one.
Future<void> scheduleReminder({required String id, required String title, required String body, required DateTime at}) async {
  if (!_ready || !at.isAfter(DateTime.now())) return;
  final when = tz.TZDateTime.from(at, tz.UTC);
  final nid = notificationIdFor(id);
  Future<void> schedule(AndroidScheduleMode mode) => _plugin.zonedSchedule(
        nid,
        title,
        body,
        when,
        _details,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
  try {
    await schedule(AndroidScheduleMode.exactAllowWhileIdle);
  } catch (_) {
    try {
      await schedule(AndroidScheduleMode.inexactAllowWhileIdle); // exact alarms not granted
    } catch (e) {
      debugPrint('scheduleReminder($id) failed: $e');
    }
  }
}

Future<void> cancelReminder(String id) async {
  if (!_ready) return;
  try {
    await _plugin.cancel(notificationIdFor(id));
  } catch (e) {
    debugPrint('cancelReminder($id) failed: $e');
  }
}

/// Replaces every reminder previously scheduled for [group] (e.g. 'prayer', 'prep') with [reminders].
/// Keeps the set of scheduled ids in shared_preferences so stale reminders never fire.
Future<void> replaceReminders(String group, List<PlannedReminder> reminders) async {
  if (!_ready) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final all = prefs.getStringList(_kGroupsKey) ?? <String>[];
    final mine = '$group|';
    for (final entry in all.where((e) => e.startsWith(mine))) {
      await cancelReminder(entry.substring(mine.length));
    }
    final kept = all.where((e) => !e.startsWith(mine)).toList();
    for (final r in reminders) {
      await scheduleReminder(id: r.id, title: r.title, body: r.body, at: r.at);
      kept.add('$mine${r.id}');
    }
    await prefs.setStringList(_kGroupsKey, kept);
  } catch (e) {
    debugPrint('replaceReminders($group) failed: $e');
  }
}
