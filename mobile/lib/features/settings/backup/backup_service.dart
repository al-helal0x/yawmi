// OWNER: Member 4. Backup & restore glue: local rows (offline), sharing, picking, applying an import plan.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/db/repo_bootstrap.dart' show localDatabase;
import '../../../core/db/settings_gate.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../shared/entity.dart';
import '../../../shared/models/models.dart';
import '../../../shared/registry.dart';
import '../../../shared/repo.dart';
import 'backup_logic.dart';
import 'csv.dart';

Future<List<Map<String, dynamic>>> _rowsOf<T extends Entity>() async => [for (final e in await repoOf<T>().list()) e.toJson()];

/// Every row of [table] as JSON. From SQLite (soft-deleted rows included) so it works with no connection;
/// with in-memory repos (Demo) only live rows exist.
Future<List<Map<String, dynamic>>> localRows(String table) async {
  final db = localDatabase;
  if (db != null) return db.allRows(table);
  switch (table) {
    case 'user_settings':
      return _rowsOf<UserSettings>();
    case 'places':
      return _rowsOf<Place>();
    case 'goals':
      return _rowsOf<Goal>();
    case 'routines':
      return _rowsOf<Routine>();
    case 'events':
      return _rowsOf<CalEvent>();
    case 'trips':
      return _rowsOf<Trip>();
    case 'sleep_logs':
      return _rowsOf<SleepLog>();
    case 'activities':
      return _rowsOf<Activity>();
    case 'journal_entries':
      return _rowsOf<JournalEntry>();
    case 'ideas':
      return _rowsOf<Idea>();
    case 'prayer_cache':
      return _rowsOf<PrayerDay>();
    case 'quran_segments':
      return _rowsOf<QuranSegmentRow>();
    case 'quran_tests':
      return _rowsOf<QuranTestRow>();
    case 'habits':
      return _rowsOf<Habit>();
    case 'habit_logs':
      return _rowsOf<HabitLog>();
    case 'step_lists':
      return _rowsOf<StepList>();
    case 'step_logs':
      return _rowsOf<StepLog>();
  }
  return const [];
}

Future<Map<String, List<Map<String, dynamic>>>> collectAllLocalRows() async => {for (final t in kSyncTables) t: await localRows(t)};

/// `id -> updated_at` of every local row, for the merge decision.
Future<Map<String, Map<String, DateTime>>> localIndex() async {
  final out = <String, Map<String, DateTime>>{};
  for (final t in kSyncTables) {
    final m = <String, DateTime>{};
    for (final r in await localRows(t)) {
      final id = r['id'];
      if (id is String) m[id] = DateTime.tryParse('${r['updated_at']}') ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
    out[t] = m;
  }
  return out;
}

Future<void> _share(String name, List<int> bytes, String mime) async {
  await Share.shareXFiles(
    [XFile.fromData(Uint8List.fromList(bytes), name: name, mimeType: mime)],
    fileNameOverrides: [name],
  );
}

/// Full JSON backup, built from the local data.
Future<void> exportBackupJson() async {
  final now = DateTime.now();
  final doc = buildBackup(await collectAllLocalRows(), now);
  await _share(backupFileName(now), utf8.encode(const JsonEncoder.withIndent('  ').convert(doc)), 'application/json');
}

/// One table as CSV (UTF-8 with BOM). Returns false when the table is empty (nothing shared).
Future<bool> exportTableCsv(String table) async {
  final rows = [
    for (final r in await localRows(table))
      if (r['deleted_at'] == null) r // a CSV is for reading: soft-deleted rows stay in the JSON backup only
  ];
  if (rows.isEmpty) return false;
  await _share(csvFileName(table, DateTime.now()), utf8.encode(tableToCsv(rows)), 'text/csv');
  return true;
}

class PickedFile {
  const PickedFile(this.name, this.bytes);
  final String name;
  final List<int> bytes;
  bool get isCsv => name.toLowerCase().endsWith('.csv');
}

/// Lets the user choose a backup/CSV file. null = cancelled. Throws [BackupException] if it cannot be read.
Future<PickedFile?> pickBackupFile() async {
  final res = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
  if (res == null || res.files.isEmpty) return null;
  final f = res.files.first;
  final bytes = f.bytes;
  if (bytes == null) throw const BackupException('read_failed', 'تعذّرت قراءة الملف');
  return PickedFile(f.name, bytes);
}

/// Dry run for a picked file (JSON backup or ideas CSV). Writes nothing.
Future<ImportPlan> planFromFile(PickedFile f, {required bool includeSettings}) async {
  if (f.isCsv) return planIdeasCsv(f.bytes, local: await localIndex());
  final parsed = parseBackup(f.bytes);
  return planImport(parsed, local: await localIndex(), includeSettings: includeSettings);
}

class ImportReport {
  const ImportReport(this.plan, {required this.failed});
  final ImportPlan plan;
  final int failed;
}

Future<void> _upsertTyped(String table, Entity e) async {
  switch (table) {
    case 'user_settings':
      await repoOf<UserSettings>().upsert(e as UserSettings);
      break;
    case 'places':
      await repoOf<Place>().upsert(e as Place);
      break;
    case 'goals':
      await repoOf<Goal>().upsert(e as Goal);
      break;
    case 'routines':
      await repoOf<Routine>().upsert(e as Routine);
      break;
    case 'events':
      await repoOf<CalEvent>().upsert(e as CalEvent);
      break;
    case 'trips':
      await repoOf<Trip>().upsert(e as Trip);
      break;
    case 'sleep_logs':
      await repoOf<SleepLog>().upsert(e as SleepLog);
      break;
    case 'activities':
      await repoOf<Activity>().upsert(e as Activity);
      break;
    case 'journal_entries':
      await repoOf<JournalEntry>().upsert(e as JournalEntry);
      break;
    case 'ideas':
      await repoOf<Idea>().upsert(e as Idea);
      break;
  }
}

/// Applies a confirmed plan. With SQLite the row is written with its ORIGINAL `updated_at` (so later merges
/// still work) and marked dirty, so the sync engine uploads it; in Demo (memory) the repo upsert is used.
/// A row that fails to write is counted in [ImportReport.failed] and does not stop the import.
Future<ImportReport> applyImport(ImportPlan plan, {void Function(int done, int total)? onProgress}) async {
  final db = localDatabase;
  var failed = 0;
  var done = 0;
  for (final w in plan.writes) {
    try {
      if (db != null) {
        await db.putLocal(w.table, w.entity.toJson());
      } else {
        await _upsertTyped(w.table, w.entity);
      }
    } catch (_) {
      failed++;
    }
    onProgress?.call(++done, plan.writes.length);
  }
  if (plan.writes.any((w) => w.table == 'user_settings')) {
    try {
      await SettingsGate.refresh();
    } catch (_) {}
  }
  unawaited(syncNow()); // upload what was imported (no-op in Demo / signed out)
  return ImportReport(plan, failed: failed);
}
