// OWNER: Member 4. Backup/restore rules of contracts/backup_format.md. Pure Dart (no Flutter / repos):
// validate -> dry-run plan (preview) -> list of writes. Results must be identical to the web implementation.
import 'dart:convert';

import '../../../shared/entity.dart';
import '../../../shared/enums.dart';
import '../../../shared/models/models.dart';
import '../../../shared/registry.dart';
import 'csv.dart';

const String kBackupFormat = 'yawmi-backup';
const int kBackupVersion = 2;
const int kMaxBackupBytes = 20 * 1024 * 1024;

/// Foreign keys per table: column -> referenced table.
const Map<String, Map<String, String>> kForeignKeys = {
  'routines': {'place_id': 'places', 'companion_goal_id': 'goals'},
  'events': {'place_id': 'places', 'routine_id': 'routines'},
  'trips': {'from_place_id': 'places', 'to_place_id': 'places'},
  'activities': {'goal_id': 'goals', 'event_id': 'events'},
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

      Entity entity;
      try {
        entity = f[table]!(candidate);
      } catch (_) {
        counts.invalid++; // missing required field, unknown enum, bad date...
        continue;
      }

      // stripped columns = file columns that do not exist in the contract (+ user_id / search)
      final known = entity.toJson().keys.toSet();
      for (final k in row.keys) {
        if ((!known.contains(k) || k == 'user_id' || k == 'search') && !plan.strippedColumns.contains(k)) {
          plan.strippedColumns.add(k);
        }
      }

      accepted.putIfAbsent(table, () => <String>{}).add(id);
      final localTs = localRows[id];
      final bool isNew = localTs == null;
      if (!isNew && !fileTs.isAfter(localTs)) {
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

List<String> _splitTags(String s) {
  final t = s.trim();
  if (t.isEmpty) return const [];
  if (t.startsWith('[')) {
    try {
      final d = jsonDecode(t);
      if (d is List) return [for (final e in d) e.toString().trim()].where((e) => e.isNotEmpty).toList();
    } catch (_) {}
  }
  return t.split(RegExp(r'[;|،,]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
}

IdeaKind? _kindOf(String s) {
  final t = s.trim().toLowerCase();
  if (t.isEmpty) return IdeaKind.other;
  for (final k in IdeaKind.values) {
    if (k.wire == t || k.labelAr == s.trim()) return k;
  }
  return null;
}

IdeaStatus? _statusOf(String s) {
  final t = s.trim().toLowerCase();
  if (t.isEmpty) return IdeaStatus.inbox;
  for (final k in IdeaStatus.values) {
    if (k.wire == t || k.labelAr == s.trim()) return k;
  }
  return null;
}

/// Plan for importing ideas from CSV (columns `title,body,kind,status,tags,link_url`). Every valid line becomes a NEW idea.
ImportPlan planIdeasCsv(List<int> bytes) {
  if (bytes.length > kMaxBackupBytes) {
    throw const BackupException('too_large', 'حجم الملف أكبر من 20 ميغابايت');
  }
  String text;
  try {
    text = utf8.decode(bytes, allowMalformed: false);
  } catch (_) {
    throw const BackupException('bad_csv', 'تعذّرت قراءة ملف CSV (يجب أن يكون بترميز UTF-8)');
  }
  final rows = parseCsv(text);
  if (rows.isEmpty) throw const BackupException('bad_csv', 'ملف CSV فارغ');
  final header = [for (final h in rows.first) h.trim().toLowerCase()];
  if (!header.contains('title')) {
    throw const BackupException('bad_csv', 'يجب أن يحوي ملف CSV عمود «title» في السطر الأول');
  }
  final plan = ImportPlan(includeSettings: false);
  for (final h in header) {
    if (h.isNotEmpty && !kIdeasCsvColumns.contains(h)) plan.warnings.add('csv_unknown_column:$h');
  }
  final counts = plan.preview.putIfAbsent('ideas', () => TableCounts());
  String cell(List<String> r, String col) {
    final i = header.indexOf(col);
    return i < 0 || i >= r.length ? '' : r[i];
  }

  for (final r in rows.skip(1)) {
    final title = cell(r, 'title').trim();
    final kind = _kindOf(cell(r, 'kind'));
    final status = _statusOf(cell(r, 'status'));
    if (title.isEmpty || kind == null || status == null) {
      counts.invalid++;
      continue;
    }
    final body = cell(r, 'body').trim();
    final link = cell(r, 'link_url').trim();
    final idea = Idea.create(
      title: title,
      body: body.isEmpty ? null : body,
      kind: kind,
      status: status,
      tags: _splitTags(cell(r, 'tags')),
      linkUrl: link.isEmpty ? null : link,
    );
    counts.created++;
    plan.writes.add(PlannedWrite('ideas', idea, isNew: true));
  }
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
    case 'csv_unknown_column':
      return 'عمود غير معروف في CSV تم تجاهله: ${p.sublist(1).join(':')}';
  }
  return code;
}
