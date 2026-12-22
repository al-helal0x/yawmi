// OWNER: Member 4. Pure texts of the "حالة المزامنة" screen. No Flutter imports.
import '../../core/sync/sync_core.dart' show SyncStatus;
import '../../core/sync/sync_reliability.dart';
import 'sync_status_strings.dart';

/// The app version shown in the diagnostics (keep in step with pubspec.yaml `version`).
const String kAppVersionLabel = '0.1.0+1';

/// The status in neutral words. [needsSignIn] = the refresh token is no longer valid.
String syncStatusWord(SyncStatus status, {required bool needsSignIn}) {
  if (needsSignIn) return SyncStatusStrings.signInAgain;
  switch (status) {
    case SyncStatus.idle:
      return SyncStatusStrings.idle;
    case SyncStatus.syncing:
      return SyncStatusStrings.syncing;
    case SyncStatus.offline:
      return SyncStatusStrings.offline;
    case SyncStatus.error:
      return SyncStatusStrings.retrying;
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

String clockOf(DateTime t) {
  final l = t.toLocal();
  return '${_two(l.hour)}:${_two(l.minute)}';
}

/// One line of the event list: time, what happened, the table and the short code when there is one, the repeat count.
String eventLine(SyncEvent e) {
  final label = SyncStatusStrings.kinds[e.kind] ?? e.kind;
  final parts = [
    clockOf(e.at),
    label,
    if (e.table != null) e.table!,
    if (e.code != null) e.code!,
    if (e.count > 1) '×${e.count}',
  ];
  return parts.join(' · ');
}

/// Unsent changes per table, only tables with something, in table order of [counts].
List<String> unsentLines(Map<String, int> counts) => [for (final e in counts.entries) if (e.value > 0) SyncStatusStrings.unsentRow(e.key, e.value)];

/// Newest first, for display.
List<SyncEvent> eventsNewestFirst(Iterable<SyncEvent> events) => events.toList().reversed.toList();
