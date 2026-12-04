// OWNER: Member 5. Receives text/links shared from other apps -> Idea(source: share).
// Safe: never throws (denied/unsupported platform/emulator/tests just return).
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../../core/notifications/notification_service.dart';
import '../../shared/enums.dart';
import 'idea_reminders.dart';
import 'ideas_providers.dart';
import 'ideas_strings.dart';

StreamSubscription<List<SharedMediaFile>>? _sub;

Future<void> initShareReceiver() async {
  // Prayer times may have changed since the reminders were scheduled: recompute them (fire-and-forget, never throws).
  unawaited(rescheduleIdeaReminders());
  if (kIsWeb) return;
  if (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS) return;
  try {
    await _sub?.cancel();
    final initial = await ReceiveSharingIntent.instance.getInitialMedia();
    await _handle(initial);
    await ReceiveSharingIntent.instance.reset();
    _sub = ReceiveSharingIntent.instance.getMediaStream().listen(
      (files) async {
        await _handle(files);
        await ReceiveSharingIntent.instance.reset();
      },
      onError: (_) {},
    );
  } catch (_) {
    // MissingPluginException on simulators etc. — sharing is optional.
  }
}

Future<void> _handle(List<SharedMediaFile> files) async {
  var saved = 0;
  for (final f in files) {
    if (f.type != SharedMediaType.text && f.type != SharedMediaType.url) continue;
    try {
      final idea = await captureIdea(text: f.path, source: IdeaSource.share, fromShare: true);
      if (idea != null) saved++;
    } catch (_) {}
  }
  if (saved > 0) await _notifySaved();
}

Future<void> _notifySaved() async {
  try {
    await scheduleReminder(
      id: 'share-saved',
      title: IdeasStrings.shareSavedTitle,
      body: IdeasStrings.shareSavedBody,
      at: DateTime.now().add(const Duration(seconds: 1)),
    );
  } catch (_) {}
}
