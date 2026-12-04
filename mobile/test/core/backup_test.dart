// OWNER: Member 4. Backup/restore: shared vectors (backup_sample.json -> backup_import_expected.json), CSV, validation.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yawmi/features/settings/backup/backup_logic.dart';
import 'package:yawmi/features/settings/backup/csv.dart';
import 'package:yawmi/shared/enums.dart';
import 'package:yawmi/shared/models/models.dart';

List<int> _bytes(Object doc) => utf8.encode(jsonEncode(doc));

Map<String, Map<String, DateTime>> _localFrom(Map<String, dynamic> state) => {
      for (final t in state.entries)
        t.key: {for (final r in t.value as List) (r as Map)['id'] as String: DateTime.parse(r['updated_at'] as String)},
    };

void main() {
  final sample = File('../contracts/test_vectors/backup_sample.json').readAsBytesSync();
  final expectedDoc = jsonDecode(File('../contracts/test_vectors/backup_import_expected.json').readAsStringSync()) as Map<String, dynamic>;
  final expected = Map<String, dynamic>.of(expectedDoc['expected'] as Map<String, dynamic>)..remove('notes'); // notes = prose
  final local = _localFrom(expectedDoc['local_state'] as Map<String, dynamic>);

  group('shared vector', () {
    test('preview, warnings and stripped columns match backup_import_expected.json exactly', () {
      final plan = planImport(parseBackup(sample), local: local);
      expect(plan.toJson(), expected);
    });

    test('the plan writes only new/updated rows, in FK order, owned by the importing user', () {
      final plan = planImport(parseBackup(sample), local: local);
      final names = plan.writes.map((w) => '${w.table}:${w.isNew ? 'new' : 'upd'}').toList();
      expect(names, ['places:new', 'routines:new', 'ideas:new', 'ideas:upd']);
      for (final w in plan.writes) {
        expect(w.entity.toJson().containsKey('user_id'), false); // never the file's OLD-USER
      }
    });

    test('the file keeps updated_at (the merge decision is based on it)', () {
      final plan = planImport(parseBackup(sample), local: local);
      final upd = plan.writes.firstWhere((w) => !w.isNew);
      expect(upd.entity.toJson()['updated_at'], '2026-12-01T09:00:00.000Z');
      expect(upd.entity.toJson()['title'], 'فكرة معدّلة (أحدث)');
    });

    test('the dangling place_id is nulled in the written routine', () {
      final plan = planImport(parseBackup(sample), local: local);
      final r = plan.writes.firstWhere((w) => w.table == 'routines').entity.toJson();
      expect(r['place_id'], isNull);
    });

    test('a FK that exists in the same file is kept (places is imported before routines)', () {
      final doc = jsonDecode(utf8.decode(sample)) as Map<String, dynamic>;
      final routines = (doc['tables']['routines'] as List).first as Map<String, dynamic>;
      routines['place_id'] = '00000000-0000-4000-8000-0000000000b1'; // the place in the file
      final plan = planImport(parseBackup(_bytes(doc)), local: local);
      expect(plan.warnings, ['unknown_table:mystery_table']);
      expect(plan.writes.firstWhere((w) => w.table == 'routines').entity.toJson()['place_id'], '00000000-0000-4000-8000-0000000000b1');
    });

    test('include_settings=true imports settings; a different local id is reused (unique per user)', () {
      final withLocal = {
        ...local,
        'user_settings': {'00000000-0000-4000-8000-0000000000ee': DateTime.parse('2026-01-01T00:00:00Z')},
      };
      final plan = planImport(parseBackup(sample), local: withLocal, includeSettings: true);
      expect(plan.preview['user_settings']!.toJson(), {'new': 0, 'updated': 1, 'skipped': 0, 'invalid': 0});
      expect(plan.writes.firstWhere((w) => w.table == 'user_settings').entity.id, '00000000-0000-4000-8000-0000000000ee');
      expect(plan.preview['prayer_cache']!.toJson()['skipped'], 1); // still never imported
    });

    test('running the import twice is idempotent: nothing new/updated the second time', () {
      final plan = planImport(parseBackup(sample), local: local);
      final after = {for (final e in local.entries) e.key: Map<String, DateTime>.of(e.value)};
      for (final w in plan.writes) {
        (after[w.table] ??= {})[w.entity.id] = DateTime.parse(w.entity.toJson()['updated_at'] as String);
      }
      final second = planImport(parseBackup(sample), local: after);
      expect(second.writes, isEmpty);
      expect(second.totalInvalid, 1);
    });
  });

  group('validation (rule 1)', () {
    String? err(List<int> b) {
      try {
        parseBackup(b);
        return null;
      } on BackupException catch (e) {
        return e.code;
      }
    }

    test('accepts versions 1 and 2, rejects newer / unsupported / wrong format / bad json / too large', () {
      expect(err(_bytes({'format': 'yawmi-backup', 'version': 1, 'tables': {}})), isNull);
      expect(err(_bytes({'format': 'yawmi-backup', 'version': 2, 'tables': {}})), isNull);
      expect(err(_bytes({'format': 'yawmi-backup', 'version': 3, 'tables': {}})), 'newer_version');
      expect(err(_bytes({'format': 'yawmi-backup', 'version': 0, 'tables': {}})), 'bad_version');
      expect(err(_bytes({'format': 'other', 'version': 2, 'tables': {}})), 'bad_format');
      expect(err(_bytes([1, 2])), 'bad_format');
      expect(err(utf8.encode('{not json')), 'invalid_json');
      expect(err(List<int>.filled(kMaxBackupBytes + 1, 32)), 'too_large');
    });

    test('newer-version message is the contract one', () {
      try {
        parseBackup(_bytes({'format': 'yawmi-backup', 'version': 9, 'tables': {}}));
      } on BackupException catch (e) {
        expect(e.message, 'ملف من إصدار أحدث');
      }
    });

    test('invalid rows: bad id, missing updated_at, unknown enum, bad date, non-object', () {
      final id = '00000000-0000-4000-8000-0000000000f1';
      final doc = {
        'format': 'yawmi-backup',
        'version': 1,
        'tables': {
          'ideas': [
            {'id': 'not-a-uuid', 'title': 'x', 'updated_at': '2026-01-01T00:00:00Z'},
            {'id': id, 'title': 'x'},
            {'id': id, 'title': 'x', 'kind': 'weird', 'updated_at': '2026-01-01T00:00:00Z'},
            {'id': id, 'title': 'x', 'updated_at': 'yesterday'},
            'string',
            {'id': id, 'title': 'ok', 'updated_at': '2026-01-01T00:00:00Z'}, // v1 file without created_at / phase-2 fields
          ],
        },
      };
      final plan = planImport(parseBackup(_bytes(doc)), local: const {});
      expect(plan.preview['ideas']!.toJson(), {'new': 1, 'updated': 0, 'skipped': 0, 'invalid': 5});
    });

    test('a v1 file (no phase-2 columns) imports with defaults', () {
      final doc = {
        'format': 'yawmi-backup',
        'version': 1,
        'tables': {
          'user_settings': [
            {'id': '00000000-0000-4000-8000-0000000000e2', 'updated_at': '2026-01-01T00:00:00Z', 'created_at': '2026-01-01T00:00:00Z'}
          ],
          'events': [
            {'id': '00000000-0000-4000-8000-0000000000e3', 'title': 'e', 'starts_at': '2026-01-01T10:00:00Z', 'ends_at': '2026-01-01T11:00:00Z', 'updated_at': '2026-01-01T00:00:00Z'}
          ],
        },
      };
      final plan = planImport(parseBackup(_bytes(doc)), local: const {}, includeSettings: true);
      expect(plan.totalNew, 2);
      final s = plan.writes.firstWhere((w) => w.table == 'user_settings').entity as UserSettings;
      expect(s.bedtimeToleranceMin, 30);
      expect(s.targetBedtime, isNull);
      final e = plan.writes.firstWhere((w) => w.table == 'events').entity as CalEvent;
      expect(e.anchorPrayer, isNull);
    });

    test('soft-deleted rows follow the same rules (newer deletion wins)', () {
      final id = '00000000-0000-4000-8000-0000000000f2';
      final doc = {
        'format': 'yawmi-backup',
        'version': 2,
        'tables': {
          'ideas': [
            {'id': id, 'title': 'gone', 'updated_at': '2026-05-01T00:00:00Z', 'deleted_at': '2026-05-01T00:00:00Z'}
          ],
        },
      };
      final newer = planImport(parseBackup(_bytes(doc)), local: {'ideas': {id: DateTime.parse('2026-01-01T00:00:00Z')}});
      expect(newer.preview['ideas']!.updated, 1);
      expect((newer.writes.single.entity.deletedAt) != null, true);
      final older = planImport(parseBackup(_bytes(doc)), local: {'ideas': {id: DateTime.parse('2026-09-01T00:00:00Z')}});
      expect(older.preview['ideas']!.skipped, 1);
    });
  });

  group('export', () {
    test('buildBackup has format/version and all 11 tables in order; file names follow the contract', () {
      final now = DateTime(2026, 12, 2, 10, 5);
      final b = buildBackup({'ideas': [{'id': 'x'}]}, now);
      expect(b['format'], 'yawmi-backup');
      expect(b['version'], 2);
      expect((b['tables'] as Map).keys.toList(), ['user_settings', 'places', 'goals', 'routines', 'events', 'trips', 'sleep_logs', 'activities', 'journal_entries', 'ideas', 'prayer_cache']);
      expect(backupFileName(now), 'yawmi-backup-20261202-1005.json');
      expect(csvFileName('ideas', now), 'yawmi-ideas-20261202.csv');
    });

    test('export -> import round trip restores everything on an empty device', () {
      final i1 = Idea.create(title: 'كتاب', kind: IdeaKind.book, tags: ['a', 'b']);
      final g1 = Goal.create(title: 'قراءة', weeklyTargetMin: 120);
      final backup = buildBackup({'ideas': [i1.toJson()], 'goals': [g1.toJson()]}, DateTime.now());
      final plan = planImport(parseBackup(_bytes(backup)), local: const {});
      expect(plan.totalNew, 2);
      expect(plan.totalInvalid, 0);
      expect(plan.writes.map((w) => w.table).toList(), ['goals', 'ideas']);
      expect((plan.writes.last.entity as Idea).tags, ['a', 'b']);
    });
  });

  group('CSV', () {
    test('toCsv: BOM, header, quoting, lists, nulls', () {
      final out = toCsv([
        {'title': 'a, b', 'body': 'say "hi"', 'tags': ['x', 'y'], 'link_url': null, 'n': 3},
        {'title': 'سطر\nجديد', 'body': null, 'tags': [], 'link_url': 'u', 'n': true},
      ]);
      expect(out.startsWith('\uFEFF'), true);
      final back = parseCsv(out);
      expect(back[0], ['title', 'body', 'tags', 'link_url', 'n']);
      expect(back[1], ['a, b', 'say "hi"', 'x;y', '', '3']);
      expect(back[2], ['سطر\nجديد', '', '', 'u', 'true']);
    });

    test('parseCsv: CRLF/LF, empty lines, quotes', () {
      expect(parseCsv('a,b\r\n1,"2,3"\n\n4,5'), [['a', 'b'], ['1', '2,3'], ['4', '5']]);
      expect(parseCsv('x,"a""b"'), [['x', 'a"b']]);
    });

    test('ideas CSV import: valid, invalid (no title / bad kind), defaults, tags, unknown columns', () {
      const csv = '\uFEFFtitle,body,kind,status,tags,link_url,extra\r\n'
          'كتاب جيد,ملاحظات,book,active,"قراءة;تطوير",https://x.y,1\r\n'
          ',بلا عنوان,other,inbox,,,\r\n'
          'نوع خاطئ,,weird,,,,\r\n'
          'بسيطة\r\n'
          'بالعربية,,مشروع,منجز,a|b,,\r\n';
      final plan = planIdeasCsv(utf8.encode(csv));
      expect(plan.preview['ideas']!.toJson(), {'new': 3, 'updated': 0, 'skipped': 0, 'invalid': 2});
      expect(plan.warnings, ['csv_unknown_column:extra']);
      final ideas = plan.writes.map((w) => w.entity as Idea).toList();
      expect(ideas[0].kind, IdeaKind.book);
      expect(ideas[0].status, IdeaStatus.active);
      expect(ideas[0].tags, ['قراءة', 'تطوير']);
      expect(ideas[0].linkUrl, 'https://x.y');
      expect(ideas[1].kind, IdeaKind.other);
      expect(ideas[1].status, IdeaStatus.inbox);
      expect(ideas[2].kind, IdeaKind.project);
      expect(ideas[2].status, IdeaStatus.done);
      expect(ideas[2].tags, ['a', 'b']);
    });

    test('ideas CSV without a title column is rejected; ideas exported as CSV can be re-imported', () {
      var code = '';
      try {
        planIdeasCsv(utf8.encode('name\nx'));
      } on BackupException catch (e) {
        code = e.code;
      }
      expect(code, 'bad_csv');
      final i = Idea.create(title: 'فكرة، فيها فاصلة', body: 'سطر1\nسطر2', kind: IdeaKind.task, tags: ['t1', 't2']);
      final csv = toCsv([i.toJson()]);
      final plan = planIdeasCsv(utf8.encode(csv));
      final back = plan.writes.single.entity as Idea;
      expect(back.title, 'فكرة، فيها فاصلة');
      expect(back.body, 'سطر1\nسطر2');
      expect(back.kind, IdeaKind.task);
      expect(back.tags, ['t1', 't2']);
    });
  });

  test('warning texts are readable', () {
    expect(describeWarning('unknown_table:x'), contains('x'));
    expect(describeWarning('fk_nulled:routines.place_id:1'), contains('routines.place_id'));
  });
}
