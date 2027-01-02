// OWNER: Member 4. Backup/restore rules of contracts/backup_format.md. Pure Dart (no Flutter / repos):
// validate -> dry-run plan (preview) -> list of writes. Results must be identical to the web implementation.
import 'dart:convert';

import '../../../shared/entity.dart';
import '../../../shared/enums.dart';
import '../../../shared/phase4.dart';
import '../../../shared/registry.dart';
import 'csv.dart';

const String kBackupFormat = 'yawmi-backup';
const int kBackupVersion = 2;
const int kMaxBackupBytes = 20 * 1024 * 1024;

/// Foreign keys per table: column -> referenced table.
const Map<String, Map<String, String>> kForeignKeys = {
  'routines': {'place_id': 'places', 'companion_goal_id': 'goals', 'from_place_id': 'places', 'to_place_id': 'places'},
  'events': {'place_id': 'places', 'routine_id': 'routines', 'from_place_id': 'places', 'to_place_id': 'places'},
  'trips': {'from_place_id': 'places', 'to_place_id': 'places'},
  'activities': {'goal_id': 'goals', 'event_id': 'events'},
  'quran_tests': {'segment_id': 'quran_segments'},
  'habits': {'goal_id': 'goals'},
  'habit_logs': {'habit_id': 'habits'},
  'step_logs': {'list_id': 'step_lists'},
};

final RegExp _uuidRe = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

/// Error shown to the user (Arabic); nothing is written when thrown.
class BackupException implements Exception {
  const BackupException(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => message;
}

// ---------------------------------------------------------------- export

String _two(int n) => n.toString().padLeft(2, '0');

/// `yawmi-backup-YYYYMMDD-HHMM.json`
String backupFileName(DateTime now) => 'yawmi-backup-${now.year}${_two(now.month)}${_two(now.day)}-${_two(now.hour)}${_two(now.minute)}.json';

/// `yawmi-<table>-YYYYMMDD.csv`
String csvFileName(String table, DateTime now) => 'yawmi-$table-${now.year}${_two(now.month)}${_two(now.day)}.csv';

/// Full backup document. Every known table is present (possibly empty), in `kSyncTables` order.
Map<String, dynamic> buildBackup(Map<String, List<Map<String, dynamic>>> tables, DateTime now) => {
      'format': kBackupFormat,
      'version': kBackupVersion,
      'exported_at': now.toUtc().toIso8601String(),
      'tables': {for (final t in kSyncTables) t: tables[t] ?? <Map<String, dynamic>>[]},
    };

// ---------------------------------------------------------------- parse

class ParsedBackup {
  const ParsedBackup({required this.version, required this.tables});
  final int version;

  /// table name -> raw value from the file (normally a List of rows).
  final Map<String, Object?> tables;
}

/// Validates size, JSON, format and version (rule 1).
ParsedBackup parseBackup(List<int> bytes) {
  if (bytes.length > kMaxBackupBytes) {
    throw const BackupException('too_large', 'حجم الملف أكبر من 20 ميغابايت');
  }
  Object? doc;
  try {
    doc = jsonDecode(utf8.decode(bytes, allowMalformed: false));
  } catch (_) {
    throw const BackupException('invalid_json', 'الملف ليس نسخة احتياطية صالحة (JSON غير صالح)');
  }
  if (doc is! Map || doc['format'] != kBackupFormat) {
    throw const BackupException('bad_format', 'هذا الملف ليس نسخة احتياطية من «يومي»');
  }
  final v = doc['version'];
  if (v is! int || v < 1) {
    throw const BackupException('bad_version', 'إصدار النسخة غير مدعوم');
  }
  if (v > kBackupVersion) {
    throw const BackupException('newer_version', 'ملف من إصدار أحدث');
  }
  final t = doc['tables'];
  if (t is! Map) {
    throw const BackupException('bad_format', 'هذا الملف ليس نسخة احتياطية من «يومي»');
  }
  return ParsedBackup(version: v, tables: {for (final e in t.entries) e.key.toString(): e.value});
}

// ---------------------------------------------------------------- plan

class TableCounts {
  int created = 0;
  int updated = 0;
  int skipped = 0;
  int invalid = 0;
  Map<String, int> toJson() => {'new': created, 'updated': updated, 'skipped': skipped, 'invalid': invalid};
}

class PlannedWrite {
  const PlannedWrite(this.table, this.entity, {required this.isNew});
  final String table;
  final Entity entity;
  final bool isNew;
}

class ImportPlan {
  ImportPlan({required this.includeSettings});
  final bool includeSettings;
  final Map<String, TableCounts> preview = {};
  final List<String> warnings = [];
  final List<String> strippedColumns = [];
  final List<PlannedWrite> writes = [];

  int get totalNew => preview.values.fold(0, (s, c) => s + c.created);
  int get totalUpdated => preview.values.fold(0, (s, c) => s + c.updated);
  int get totalSkipped => preview.values.fold(0, (s, c) => s + c.skipped);
  int get totalInvalid => preview.values.fold(0, (s, c) => s + c.invalid);
  bool get hasChanges => writes.isNotEmpty;

  /// Same shape as `expected` in backup_import_expected.json.
  Map<String, dynamic> toJson() => {
        'mode': 'merge',
        'include_settings': includeSettings,
        'preview': {for (final e in preview.entries) e.key: e.value.toJson()},
        'warnings': List<String>.of(warnings),
        'stripped_columns': List<String>.of(strippedColumns),
      };
}

/// Dry-run of an import in `merge` mode. [local] = for every table, `id -> updated_at` of ALL local rows
/// (soft-deleted included). Rows are processed table by table in `kSyncTables` order (FK-safe).
ImportPlan planImport(
  ParsedBackup backup, {
  required Map<String, Map<String, DateTime>> local,
  bool includeSettings = false,
  bool existingWins = false, // CSV imports: a row that already exists locally is always skipped
  Map<String, Entity Function(Map<String, dynamic>)>? factories,
}) {
  final f = factories ?? kEntityFactories;
  final plan = ImportPlan(includeSettings: includeSettings);

  for (final name in backup.tables.keys) {
    if (!kSyncTables.contains(name)) plan.warnings.add('unknown_table:$name');
  }

  final accepted = <String, Set<String>>{}; // ids of valid rows per table (for FK checks)
  final fkNulled = <String, int>{}; // "table.col" -> rows (insertion ordered)

  for (final table in kSyncTables) {
    if (!backup.tables.containsKey(table)) continue;
    final raw = backup.tables[table];
    final counts = plan.preview.putIfAbsent(table, () => TableCounts());
    if (raw is! List) {
      plan.warnings.add('invalid_table:$table');
      continue;
    }
    // prayer_cache is a cache that gets re-fetched; settings only on request.
    if (table == 'prayer_cache' || (table == 'user_settings' && !includeSettings)) {
      counts.skipped = raw.length;
      continue;
    }

    final localRows = local[table] ?? const <String, DateTime>{};
    final localSettingsId = table == 'user_settings' && localRows.isNotEmpty ? localRows.keys.first : null;

    for (final item in raw) {
      if (item is! Map) {
        counts.invalid++;
        continue;
      }
      final row = <String, dynamic>{for (final e in item.entries) e.key.toString(): e.value};

      var id = row['id'];
      final fileTs = row['updated_at'] is String ? DateTime.tryParse(row['updated_at'] as String) : null;
      if (id is! String || !_uuidRe.hasMatch(id) || fileTs == null) {
        counts.invalid++;
        continue;
      }
      // user_settings is unique per user: an imported settings row updates the local one.
      if (localSettingsId != null) id = localSettingsId;

      final candidate = Map<String, dynamic>.of(row)
        ..remove('user_id')
        ..remove('search')
        ..['id'] = id
        ..['created_at'] = row['created_at'] ?? row['updated_at'];

      // phase 4 (optional): a venue the server would refuse makes the row invalid, like an unknown enum
      final venue = candidate['prayer_venue'];
      if (table == 'places' && venue != null && (venue == 'home' || !kPrayerVenues.contains(venue))) {
        counts.invalid++;
        continue;
      }

      // round E (optional columns): a value the server's CHECK would refuse makes only that row invalid
      if (fieldColumnsInvalid(table, candidate)) {
        counts.invalid++;
        continue;
      }

      Entity entity;
      try {
        entity = f[table]!(candidate);
      } catch (_) {
        counts.invalid++; // missing required field, unknown enum, bad date...
        continue;
      }

      // stripped columns = file columns that do not exist in the contract (+ user_id / search)
      // The sync version columns are dropped too, but they are not the person's data: no notice (sync_v2.md).
      final known = entity.toJson().keys.toSet();
      for (final k in row.keys) {
        if (k == 'rev' || k == 'base_rev' || k == 'write_id') continue;
        if ((!known.contains(k) || k == 'user_id' || k == 'search') && !plan.strippedColumns.contains(k)) {
          plan.strippedColumns.add(k);
        }
      }

      accepted.putIfAbsent(table, () => <String>{}).add(id);
      final localTs = localRows[id];
      final bool isNew = localTs == null;
      if (!isNew && (existingWins || !fileTs.isAfter(localTs))) {
        counts.skipped++;
        continue;
      }

      // missing foreign key -> null + warning (only for rows that will be written)
      var nulledAny = false;
      for (final fk in (kForeignKeys[table] ?? const <String, String>{}).entries) {
        final v = candidate[fk.key];
        if (v is String) {
          final exists = (local[fk.value]?.containsKey(v) ?? false) || (accepted[fk.value]?.contains(v) ?? false);
          if (!exists) {
            candidate[fk.key] = null;
            fkNulled['$table.${fk.key}'] = (fkNulled['$table.${fk.key}'] ?? 0) + 1;
            nulledAny = true;
          }
        }
      }
      if (nulledAny) {
        try {
          entity = f[table]!(candidate);
        } catch (_) {
          counts.invalid++;
          continue;
        }
      }

      isNew ? counts.created++ : counts.updated++;
      plan.writes.add(PlannedWrite(table, entity, isNew: isNew));
    }
  }

  for (final e in fkNulled.entries) {
    plan.warnings.add('fk_nulled:${e.key}:${e.value}');
  }
  return plan;
}

// ---------------------------------------------------------------- CSV (ideas only)

const List<String> kIdeasCsvColumns = ['title', 'body', 'kind', 'status', 'tags', 'link_url'];
const Set<String> _knownIdeaCsvColumns = {...kIdeasCsvColumns, 'id', 'created_at', 'updated_at', 'deleted_at', 'priority', 'pinned'};

/// English wire value, or an Arabic label (mobile-only extension), -> wire value. Unknown text is kept as is
/// (the shared pipeline then counts the row as invalid).
String _enumText(String raw, Iterable<({String wire, String label})> options) {
  final lower = raw.toLowerCase();
  for (final o in options) {
    if (o.label == raw) return o.wire;
  }
  return lower;
}

/// Ideas CSV -> import plan, through the SAME pipeline as a JSON import (literal port of the web `csvToIdeasBackup`):
///  * a row without `id` gets the derived id of (title + NUL + body), so re-importing never duplicates;
///  * `id` / `created_at` / `updated_at` / `deleted_at` / `priority` / `pinned` are honoured when present;
///  * `title` and `body` get their Excel guard apostrophe removed;
///  * a row that already exists locally is skipped; `;` delimited files are detected.
/// Columns: title (required), body, kind, status, tags, link_url.
ImportPlan planIdeasCsv(List<int> bytes, {required Map<String, Map<String, DateTime>> local, DateTime? now}) {
  if (bytes.length > kMaxBackupBytes) {
    throw const BackupException('too_large', 'حجم الملف أكبر من 20 ميغابايت');
  }
  String text;
  try {
    text = utf8.decode(bytes, allowMalformed: false);
  } catch (_) {
    throw const BackupException('bad_csv', 'تعذّرت قراءة ملف CSV (يجب أن يكون بترميز UTF-8)');
  }
  ImportPlan empty(String warning) {
    final p = ImportPlan(includeSettings: false);
    p.preview['ideas'] = TableCounts();
    p.warnings.add(warning);
    return p;
  }

  final rows = parseCsv(text, delimiter: detectDelimiter(text));
  if (rows.isEmpty) return empty('csv_empty');
  final header = [for (final h in rows.first) h.trim().toLowerCase()];
  if (!header.contains('title')) return empty('csv_no_title_column');

  final warnings = <String>[
    for (final h in header)
      if (h.isNotEmpty && !_knownIdeaCsvColumns.contains(h)) 'csv_ignored_column:$h',
  ];
  final nowIso = (now ?? DateTime.now()).toUtc().toIso8601String();
  int idx(String n) => header.indexOf(n);
  String get(List<String> r, String n) => idx(n) >= 0 && idx(n) < r.length ? r[idx(n)].trim() : '';

  final out = <Map<String, dynamic>>[];
  for (final r in rows.skip(1)) {
    if (r.every((c) => c.trim().isEmpty)) continue;
    final title = unguardCell(get(r, 'title'));
    final body = unguardCell(idx('body') >= 0 && idx('body') < r.length ? r[idx('body')] : '');
    final row = <String, dynamic>{};
    if (title.isNotEmpty) row['title'] = title; // a missing title stays missing -> counted invalid
    row['body'] = body.trim().isNotEmpty ? body : null;
    final kind = _enumText(get(r, 'kind'), [for (final k in IdeaKind.values) (wire: k.wire, label: k.labelAr)]);
    final status = _enumText(get(r, 'status'), [for (final k in IdeaStatus.values) (wire: k.wire, label: k.labelAr)]);
    if (kind.isNotEmpty) row['kind'] = kind;
    if (status.isNotEmpty) row['status'] = status;
    row['tags'] = parseTags(get(r, 'tags'));
    row['link_url'] = get(r, 'link_url').isEmpty ? null : get(r, 'link_url');
    row['source'] = 'typed';
    final id = get(r, 'id');
    row['id'] = _uuidRe.hasMatch(id) ? id : derivedId('$title\u0000$body');
    row['created_at'] = get(r, 'created_at').isEmpty ? nowIso : get(r, 'created_at');
    row['updated_at'] = get(r, 'updated_at').isEmpty ? nowIso : get(r, 'updated_at');
    if (get(r, 'deleted_at').isNotEmpty) row['deleted_at'] = get(r, 'deleted_at');
    if (get(r, 'priority').isNotEmpty) row['priority'] = num.tryParse(get(r, 'priority')) ?? 'NaN'; // non-number => invalid row
    if (get(r, 'pinned').isNotEmpty) row['pinned'] = get(r, 'pinned').toLowerCase() == 'true';
    out.add(row);
  }

  final plan = planImport(
    ParsedBackup(version: kBackupVersion, tables: {'ideas': out}),
    local: local,
    existingWins: true,
  );
  plan.preview.putIfAbsent('ideas', () => TableCounts());
  plan.warnings.insertAll(0, warnings);
  return plan;
}

/// Human (Arabic) text for a warning code.
String describeWarning(String code) {
  final p = code.split(':');
  switch (p.first) {
    case 'unknown_table':
      return 'جدول غير معروف تم تجاهله: ${p.sublist(1).join(':')}';
    case 'invalid_table':
      return 'بيانات الجدول ${p.last} بصيغة غير صحيحة وتم تجاهلها';
    case 'fk_nulled':
      return '${p.last} صف كان يشير إلى عنصر غير موجود، فأُزيل الربط (${p[1]})';
    case 'csv_ignored_column':
      return 'عمود غير معروف في CSV تم تجاهله: ${p.sublist(1).join(':')}';
    case 'csv_empty':
      return 'ملف CSV فارغ';
    case 'csv_no_title_column':
      return 'ملف CSV بلا عمود «title» في السطر الأول، فلا شيء يُستورد';
  }
  return code;
}

bool _isInt(Object? v) => v is int || (v is num && v == v.truncate());

/// The columns of round E (field_mode / field_state, goals.unit / weekly_target_pages, activities.pages,
/// ideas.remind_before_min / group_name), checked like the server does (migration 0013). A column that is absent is fine:
/// an old file imports with the defaults. True = the row must be counted as invalid.
bool fieldColumnsInvalid(String table, Map<String, dynamic> row) {
  switch (table) {
    case 'user_settings':
      final mode = row['field_mode'];
      final state = row['field_state'];
      return (mode != null && mode is! bool) || (state != null && state is! Map);
    case 'goals':
      final unit = row['unit'];
      final pages = row['weekly_target_pages'];
      return (unit != null && unit != 'minutes' && unit != 'pages' && unit != 'both') || (pages != null && (!_isInt(pages) || (pages as num) < 0));
    case 'activities':
      final pages = row['pages'];
      return pages != null && (!_isInt(pages) || (pages as num) < 0);
    case 'ideas':
      final before = row['remind_before_min'];
      final group = row['group_name'];
      if (before != null) {
        if (before is! List || before.length > 5) return true;
        for (final v in before) {
          if (!_isInt(v) || (v as num) < 1 || v > 43200) return true;
        }
      }
      return group != null && (group is! String || group.isEmpty || group.length > 60);
    default:
      return false;
  }
}
