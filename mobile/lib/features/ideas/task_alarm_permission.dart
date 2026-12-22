// OWNER: Member 5. The exact-alarm permission (Android 12+) lets a task reminder arrive within the minute with the app
// closed; without it the system may delay a notification. It is asked ONCE, after a neutral explanation. Never throws.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'task_strings.dart';

const String _kAskedKey = 'exact_alarm_asked_v1';

AndroidFlutterLocalNotificationsPlugin? _android() {
  try {
    return FlutterLocalNotificationsPlugin().resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  } catch (_) {
    return null;
  }
}

Future<void> _markAsked() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAskedKey, true);
  } catch (_) {}
}

/// True when the question still has to be asked: Android, never asked before, and exact alarms are not allowed yet.
Future<bool> exactAlarmNeedsAsking() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kAskedKey) ?? false) return false;
    final can = await _android()?.canScheduleExactNotifications();
    if (can ?? true) {
      await _markAsked(); // already allowed (or not applicable): nothing to ask, ever
      return false;
    }
    return true;
  } catch (_) {
    return false;
  }
}

/// Explains (neutral wording) and, if the person agrees, opens the system screen for the permission. Asked once.
Future<void> offerExactAlarmOnce(BuildContext context) async {
  if (!await exactAlarmNeedsAsking()) return;
  if (!context.mounted) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text(TaskStrings.exactTitle),
      content: const Text(TaskStrings.exactBody),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(TaskStrings.exactLater)),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text(TaskStrings.exactContinue)),
      ],
    ),
  );
  await _markAsked();
  if (ok == true) {
    try {
      await _android()?.requestExactAlarmsPermission();
    } catch (_) {}
  }
}
