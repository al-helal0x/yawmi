// OWNER: Member 4. Pure texts of the "حالة المزامنة" screen. No Flutter imports.
import 'dart:convert';

import '../../core/sync/sync_core.dart' show SyncStatus;
import '../../core/sync/sync_reliability.dart';
import '../../core/sync/sync_v2.dart';
import 'sync_status_strings.dart';

/// The app version shown in the diagnostics (keep in step with pubspec.yaml `version`).
const String kAppVersionLabel = '0.1.0+1';

/// The status in neutral words. [needsSignIn] = the refresh token is no longer valid.
String syncStatusWord(SyncStatus status, {required bool needsSignIn, int conflicts = 0}) {
  if (needsSignIn) return SyncStatusStrings.signInAgain;
  // never "synced" while a row waits for a choice
  if (conflicts > 0 && status == SyncStatus.idle) return SyncStatusStrings.conflictWaiting;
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

// ------------------------------------------------------------------ conflicts

String recordKind(String table) => SyncStatusStrings.records[table] ?? table;

/// What tells the person which record this is (from their version).
String recordTitle(String table, Map<String, dynamic> row) {
  if (table == 'quran_segments') return '${row['surah']}: ${row['ayah_from']}–${row['ayah_to']}';
  for (final key in ['title', 'name', 'display_name', 'entry_date', 'date', 'tested_on', 'sleep_start', 'started_at']) {
    final v = row[key];
    if (v != null && '$v'.isNotEmpty) return fieldValue(key, v);
  }
  return '';
}

String fieldLabel(String key) => SyncStatusStrings.fields[key] ?? key;

final RegExp _timestamp = RegExp(r'^\d{4}-\d{2}-\d{2}T');

String fieldValue(String key, Object? v) {
  if (key == 'deleted_at') return v == null ? SyncStatusStrings.no : SyncStatusStrings.yes;
  if (v == null || v == '') return SyncStatusStrings.empty;
  if (v is bool) return v ? SyncStatusStrings.yes : SyncStatusStrings.no;
  if (v is Map || v is List) return jsonEncode(v);
  if (v is String && _timestamp.hasMatch(v)) return dateTimeOf(v);
  return '$v';
}

/// Local `yyyy-MM-dd HH:mm`; the text itself when it is not a timestamp.
String dateTimeOf(String iso) {
  final t = DateTime.tryParse(iso)?.toLocal();
  if (t == null) return iso;
  return '${t.year}-${_two(t.month)}-${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';
}

class FieldDifference {
  const FieldDifference(this.label, this.mine, this.theirs);
  final String label;
  final String mine;
  final String theirs;
}

/// The fields whose values differ (server columns are not compared).
List<FieldDifference> differences(Map<String, dynamic> mine, Map<String, dynamic> theirs) {
  final a = content(mine);
  final b = content(theirs);
  return [
    for (final k in {...a.keys, ...b.keys})
      if (!sameJson(a[k], b[k])) FieldDifference(fieldLabel(k), fieldValue(k, a[k]), fieldValue(k, b[k])),
  ];
}
