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
      const id = '00000000-0000-4000-8000-0000000000f1';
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
      const id = '00000000-0000-4000-8000-0000000000f2';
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
    test('buildBackup has format/version and all 17 tables in order; file names follow the contract', () {
      final now = DateTime(2026, 12, 2, 10, 5);
      final b = buildBackup({'ideas': [{'id': 'x'}]}, now);
      expect(b['format'], 'yawmi-backup');
      expect(b['version'], 2);
      expect((b['tables'] as Map).keys.toList(), ['user_settings', 'places', 'goals', 'routines', 'events', 'trips', 'sleep_logs', 'activities', 'journal_entries', 'ideas', 'prayer_cache', 'quran_segments', 'quran_tests', 'habits', 'habit_logs', 'step_lists', 'step_logs']);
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

  group('CSV — same behaviour as web/src/features/settings/backup/csv.ts', () {
    const none = <String, Map<String, DateTime>>{};
    ImportPlan plan(String csv, {Map<String, Map<String, DateTime>> local = none, DateTime? now}) => planIdeasCsv(utf8.encode(csv), local: local, now: now);
    List<Idea> ideas(ImportPlan p) => [for (final w in p.writes) w.entity as Idea];

    test('derivedId: literal values produced by the web JS implementation', () {
      // computed with the JS function in csv.ts (Node): FNV-style, UTF-16 code units, 32-bit wrap-around
      expect(derivedId('a'), 'e40c292c-2718-4d0f-8124-61b21e48f015');
      expect(derivedId('b'), 'e70c2de5-2818-4ea2-8024-601f1b48eb5c');
      expect(derivedId('x'), 'fd0c5087-1e17-4ee4-8a24-890d1548e1ea');
      expect(derivedId('فكرة 1\u0000نص'), 'fc45cc69-56a3-420a-8573-1a9faf2697e8');
      expect(derivedId('فكرة 2\u0000'), 'af0f60ff-0a87-44c4-8920-372dc08c5c42');
      expect(derivedId('\u0000'), '050c5d1f-8618-429c-8224-30e53d4920e2');
      expect(derivedId('عنوان طويل 😀\u0000سطر1\nسطر2'), 'c8dc0c9a-2c76-4285-8ab9-473cf4111b2f'); // surrogate pair
    });

    test('derivedId is deterministic, distinguishes notes and is UUID-shaped', () {
      expect(derivedId('a'), derivedId('a'));
      expect(derivedId('a') == derivedId('b'), false);
      expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-8[0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(derivedId('x')), true);
    });

    test('toCsv: BOM, CRLF, header = columns', () {
      expect(toCsv([{'a': 1, 'b': 'x'}], columns: ['a', 'b']), '\uFEFFa,b\r\n1,x\r\n');
    });

    test('quoting, nulls, lists (a;b), objects (JSON), whole doubles print like JS', () {
      final t = toCsv([
        {'a': 'x, y', 'b': 'say "hi"', 'c': 'l1\nl2', 'd': ['t1', 't2'], 'e': {'k': 1}, 'f': 5.0, 'g': true},
        {'a': null},
      ], columns: ['a', 'b', 'c', 'd', 'e', 'f', 'g']);
      final rows = parseCsv(t);
      expect(rows[1], ['x, y', 'say "hi"', 'l1\nl2', 't1;t2', '{"k":1}', '5', 'true']);
      expect(rows[2], ['', '', '', '', '', '', '']);
    });

    test('round-trips arbitrary text incl. Arabic, leading/trailing spaces and CRLF', () {
      final vals = ['مرحبا، عالم', 'a"b', ' lead', 'trail ', '', 'line\r\nbreak'];
      final rows = parseCsv(toCsv([for (final v in vals) {'v': v}], columns: ['v']));
      expect(rows.skip(1).map((r) => r[0]).toList(), vals);
    });

    test('parseCsv: LF, CRLF, CR, no trailing newline, empty input', () {
      expect(parseCsv('a,b\n1,2'), [['a', 'b'], ['1', '2']]);
      expect(parseCsv('a,b\r\n1,2\r\n'), [['a', 'b'], ['1', '2']]);
      expect(parseCsv('a,b\r1,2'), [['a', 'b'], ['1', '2']]);
      expect(parseCsv(''), <List<String>>[]);
      expect(parseCsv('a,b,c\n,"",x'), [['a', 'b', 'c'], ['', '', 'x']]);
    });

    test('; delimited files (Excel locales) are detected', () {
      expect(detectDelimiter('title;body\n'), ';');
      expect(detectDelimiter('title,body\n'), ',');
      expect(parseCsv('title;body\nx;y', delimiter: ';'), [['title', 'body'], ['x', 'y']]);
    });

    test('Excel formula guard: neutralised on export, restored on import', () {
      for (final s in ['=SUM(A1)', '+1+1', '@cmd', '- item', '-x', '\tTab', '\rCr']) {
        expect(guardCell(s).startsWith("'"), true);
        expect(unguardCell(guardCell(s)), s);
      }
      expect(guardCell('-5'), '-5'); // plain negative numbers are left alone
      expect(guardCell('-1.5'), '-1.5');
      expect(guardCell('hello'), 'hello');
      expect(unguardCell("'hello"), "'hello"); // a normal leading apostrophe is data
      final out = toCsv([{'t': '=1+1'}], columns: ['t']);
      expect(parseCsv(out)[1][0], "'=1+1");
    });

    test('tableToCsv: no user_id/search, id/created_at/updated_at/deleted_at first, soft-deleted rows left out', () {
      final t = tableToCsv([
        {'title': 'a', 'user_id': 'u', 'search': 's', 'updated_at': 'u1', 'id': 'i1', 'created_at': 'c1', 'deleted_at': null},
        {'title': 'b', 'id': 'i2', 'deleted_at': '2026-01-01T00:00:00Z'},
      ]);
      final rows = parseCsv(t);
      expect(rows[0], ['id', 'created_at', 'updated_at', 'deleted_at', 'title']);
      expect(rows.length, 2);
      expect(rows[1][4], 'a');
    });

    test('maps the documented columns; defaults come from the model', () {
      final p = plan('title,body,kind,status,tags,link_url\r\nفكرة 1,نص,book,active,"a;b",https://x.y\r\nفكرة 2,,,,,\r\n');
      expect(p.preview['ideas']!.toJson(), {'new': 2, 'updated': 0, 'skipped': 0, 'invalid': 0});
      final i = ideas(p);
      expect(i[0].title, 'فكرة 1');
      expect(i[0].body, 'نص');
      expect(i[0].kind, IdeaKind.book);
      expect(i[0].status, IdeaStatus.active);
      expect(i[0].tags, ['a', 'b']);
      expect(i[0].linkUrl, 'https://x.y');
      expect(i[1].body, isNull);
      expect(i[1].tags, isEmpty);
      expect(i[1].kind, IdeaKind.other);
      // the derived ids are the web ones
      expect(i[0].id, derivedId('فكرة 1\u0000نص'));
      expect(i[1].id, derivedId('فكرة 2\u0000'));
      expect(i[1].id, 'af0f60ff-0a87-44c4-8920-372dc08c5c42');
    });

    test('BOM and ; delimiter', () {
      final i = ideas(plan('\uFEFFtitle;body\nx;y'));
      expect(i.single.title, 'x');
      expect(i.single.body, 'y');
    });

    test('no title / unknown kind or status is invalid (counted, not written); Arabic labels are accepted', () {
      final p = plan('title,kind,status\n,book,\nok,banana,\nok2,,zzz\nfine,plan,done\nعربي,مشروع,منجز\n');
      expect(p.preview['ideas']!.toJson(), {'new': 2, 'updated': 0, 'skipped': 0, 'invalid': 3});
      expect(ideas(p).map((e) => e.title).toList(), ['fine', 'عربي']);
      expect(ideas(p)[1].kind, IdeaKind.project);
    });

    test('blank lines are ignored; unknown columns are reported (csv_ignored_column)', () {
      final p = plan('title,mood\nx,5\n\n,\n');
      expect(p.warnings, ['csv_ignored_column:mood']);
      expect(p.writes.length, 1);
      expect(p.preview['ideas']!.invalid, 0);
    });

    test('no title column / empty file => nothing to import, with the web warning codes', () {
      expect(plan('name,body\nx,y').warnings, ['csv_no_title_column']);
      expect(plan('name\nx').preview['ideas']!.toJson(), {'new': 0, 'updated': 0, 'skipped': 0, 'invalid': 0});
      expect(plan('').warnings, ['csv_empty']);
      expect(plan('name\nx').writes, isEmpty);
    });

    test('importing the same file twice does not duplicate: derived ids, existing rows skipped', () {
      const csv = 'title,body,kind,status,tags,link_url\r\nفكرة 1,نص,book,active,"a;b",https://x.y\r\nفكرة 2,,,,,\r\n';
      final first = plan(csv, now: DateTime.utc(2026, 12, 1));
      final ids = ideas(first).map((e) => e.id).toList();
      final second = plan(csv, now: DateTime.utc(2026, 12, 5), local: {'ideas': {for (final id in ids) id: DateTime.utc(2026, 12, 1)}});
      expect(ideas(plan(csv, now: DateTime.utc(2026, 12, 5))).map((e) => e.id).toList(), ids);
      expect(second.preview['ideas']!.toJson(), {'new': 0, 'updated': 0, 'skipped': 2, 'invalid': 0});
      expect(second.writes, isEmpty);
    });

    test('an exported ideas.csv re-imports with its id, updated_at and extra columns', () {
      const id = '00000000-0000-4000-8000-000000000007';
      final exported = tableToCsv([
        {'id': id, 'created_at': '2026-11-01T00:00:00Z', 'updated_at': '2026-11-02T00:00:00Z', 'title': 'x, y', 'body': 'b', 'kind': 'task', 'status': 'inbox', 'priority': 2, 'tags': ['t1', 't2'], 'source': 'voice', 'pinned': true, 'meta': {'a': 1}},
      ]);
      final p = plan(exported);
      expect(p.preview['ideas']!.created, 1);
      final e = ideas(p).single;
      expect(e.id, id);
      expect(e.title, 'x, y');
      expect(e.kind, IdeaKind.task);
      expect(e.tags, ['t1', 't2']);
      expect(e.priority, 2);
      expect(e.pinned, true);
      expect(e.toJson()['updated_at'], '2026-11-02T00:00:00.000Z');
      expect(p.warnings, ['csv_ignored_column:source', 'csv_ignored_column:meta']);
      // a row that exists locally is skipped even if the file is newer (CSV never overwrites)
      expect(plan(exported, local: {'ideas': {id: DateTime.utc(2026, 1, 1)}}).preview['ideas']!.skipped, 1);
    });

    test('guarded cells in title/body are restored on import and feed the same derived id as the web', () {
      final exported = toCsv([{'title': '=cmd', 'body': '- item'}], columns: ['title', 'body']);
      final e = ideas(plan(exported)).single;
      expect(e.title, '=cmd');
      expect(e.body, '- item');
      expect(e.id, derivedId('=cmd\u0000- item'));
    });

    test('parseTags', () {
      expect(parseTags('a; b ,c، d|e'), ['a', 'b', 'c', 'd', 'e']);
      expect(parseTags('["x","y"]'), ['x', 'y']);
      expect(parseTags('a;a'), ['a']);
      expect(parseTags(''), <String>[]);
    });
  });

  group('phase 3 columns are optional in backups', () {
    const id1 = '00000000-0000-4000-8000-0000000000c1';
    const id2 = '00000000-0000-4000-8000-0000000000c2';
    const place = '00000000-0000-4000-8000-0000000000c3';

    Map<String, dynamic> doc(Map<String, dynamic> tables, {int version = 2}) => {'format': 'yawmi-backup', 'version': version, 'tables': tables};

    test('an old (phase 2) routine / event / settings row imports with the defaults', () {
      final plan = planImport(
        parseBackup(_bytes(doc({
          'routines': [
            {'id': id1, 'title': 'قديم', 'day_of_week': 3, 'updated_at': '2026-01-01T00:00:00Z'}
          ],
          'events': [
            {'id': id2, 'title': 'e', 'starts_at': '2026-01-01T10:00:00Z', 'ends_at': '2026-01-01T11:00:00Z', 'updated_at': '2026-01-01T00:00:00Z'}
          ],
          'user_settings': [
            {'id': '00000000-0000-4000-8000-0000000000c4', 'updated_at': '2026-01-01T00:00:00Z'}
          ],
        }, version: 2))),
        local: const {},
        includeSettings: true,
      );
      expect(plan.totalInvalid, 0);
      expect(plan.totalNew, 3);
      final r = plan.writes.firstWhere((w) => w.table == 'routines').entity as Routine;
      expect(r.daysMask, isNull);
      expect(r.dayOverrides, isEmpty);
      expect(r.learn, true);
      expect(r.marginMin, isNull);
      expect(r.fromPlaceId, isNull);
      final e = plan.writes.firstWhere((w) => w.table == 'events').entity as CalEvent;
      expect(e.actualEndAt, isNull);
      final s = plan.writes.firstWhere((w) => w.table == 'user_settings').entity as UserSettings;
      expect(s.tripMarginMin, 15);
      expect(s.bedtimePrayer, isNull);
    });

    test('new columns round-trip through export -> import', () {
      final routine = Routine.fromJson({
        'id': id1, 'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-02-01T00:00:00Z',
        'title': 'جامعة', 'kind': 'university', 'day_of_week': 1, 'days_mask': 65,
        'day_overrides': {'1': {'end_time': '14:45'}, '7': {'active': false}},
        'start_mode': 'fixed', 'start_time': '08:35', 'end_mode': 'fixed', 'end_time': '13:30',
        'margin_min': 20, 'learn': false, 'from_place_id': place, 'to_place_id': place,
      });
      final event = CalEvent.fromJson({
        'id': id2, 'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-02-01T00:00:00Z', 'title': 'عودة', 'kind': 'commute',
        'starts_at': '2026-11-02T19:30:00Z', 'ends_at': '2026-11-02T20:10:00Z', 'routine_id': id1, 'is_exception': true, 'status': 'done',
        'actual_start_at': '2026-11-02T19:31:00Z', 'actual_end_at': '2026-11-02T20:00:00Z', 'from_place_id': place, 'to_place_id': place,
      });
      final settings = UserSettings.fromJson({
        'id': '00000000-0000-4000-8000-0000000000c4', 'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-02-01T00:00:00Z',
        'bedtime_prayer': 'isha', 'bedtime_offset_min': 90, 'wake_prayer': 'fajr', 'wake_offset_min': -5, 'trip_margin_min': 25,
      });
      final place1 = Place.fromJson({'id': place, 'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-01-01T00:00:00Z', 'name': 'محطة', 'latitude': 1.0, 'longitude': 2.0});
      final backup = buildBackup({'places': [place1.toJson()], 'routines': [routine.toJson()], 'events': [event.toJson()], 'user_settings': [settings.toJson()]}, DateTime.now());
      final plan = planImport(parseBackup(_bytes(backup)), local: const {}, includeSettings: true);
      expect(plan.totalInvalid, 0);
      expect(plan.warnings, isEmpty); // the place exists in the file: no fk_nulled
      expect(plan.strippedColumns, isEmpty); // the new columns are known, not "stripped"
      final r = plan.writes.firstWhere((w) => w.table == 'routines').entity as Routine;
      expect(r.daysMask, 65);
      expect(r.dayOverrides['1'], {'end_time': '14:45'});
      expect(r.marginMin, 20);
      expect(r.learn, false);
      expect(r.fromPlaceId, place);
      final e = plan.writes.firstWhere((w) => w.table == 'events').entity as CalEvent;
      expect(e.actualEndAt, DateTime.utc(2026, 11, 2, 20, 0));
      expect(e.toPlaceId, place);
      final s = plan.writes.firstWhere((w) => w.table == 'user_settings').entity as UserSettings;
      expect([s.bedtimePrayer?.wire, s.bedtimeOffsetMin, s.wakePrayer?.wire, s.wakeOffsetMin, s.tripMarginMin], ['isha', 90, 'fajr', -5, 25]);
    });

    test('a route place that is missing is nulled (fk_nulled) for the new place columns too', () {
      final plan = planImport(
        parseBackup(_bytes(doc({
          'routines': [
            {'id': id1, 'title': 'r', 'day_of_week': 1, 'updated_at': '2026-01-01T00:00:00Z', 'from_place_id': place, 'to_place_id': place}
          ],
          'events': [
            {'id': id2, 'title': 'e', 'kind': 'commute', 'starts_at': '2026-01-01T10:00:00Z', 'ends_at': '2026-01-01T11:00:00Z', 'updated_at': '2026-01-01T00:00:00Z', 'from_place_id': place}
          ],
        }))),
        local: const {},
      );
      expect(plan.warnings, ['fk_nulled:routines.from_place_id:1', 'fk_nulled:routines.to_place_id:1', 'fk_nulled:events.from_place_id:1']);
      expect((plan.writes.first.entity as Routine).fromPlaceId, isNull);
    });
  });

  group('phase 3b: anchor_routine_id / anchor_side are optional in backups', () {
    const main = '00000000-0000-4000-8000-0000000000d1';
    const leg = '00000000-0000-4000-8000-0000000000d2';
    Map<String, dynamic> doc(List<Map<String, dynamic>> routines) => {'format': 'yawmi-backup', 'version': 2, 'tables': {'routines': routines}};

    test('a file without the two columns (phase 2 / early phase 3) imports as ordinary routines', () {
      final plan = planImport(
        parseBackup(_bytes(doc([
          {'id': main, 'title': 'جامعة', 'day_of_week': 1, 'updated_at': '2026-01-01T00:00:00Z'}
        ]))),
        local: const {},
      );
      expect(plan.totalInvalid, 0);
      final r = plan.writes.single.entity as Routine;
      expect(r.anchorRoutineId, isNull);
      expect(r.anchorSide, isNull);
    });

    test('a routine + its two legs round-trip; the new columns are known (not stripped) and no FK warning', () {
      Map<String, dynamic> row(String id, Map<String, dynamic> extra) => {'id': id, 'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-02-01T00:00:00Z', 'title': id, 'day_of_week': 1, ...extra};
      final routines = [
        Routine.fromJson(row(main, {'kind': 'university'})).toJson(),
        Routine.fromJson(row(leg, {'kind': 'commute', 'start_mode': 'after_previous', 'end_mode': 'duration', 'duration_min': 120, 'anchor_routine_id': main, 'anchor_side': 'before'})).toJson(),
      ];
      final plan = planImport(parseBackup(_bytes(buildBackup({'routines': routines}, DateTime.now()))), local: const {});
      expect(plan.totalNew, 2);
      expect(plan.warnings, isEmpty);
      expect(plan.strippedColumns, isEmpty);
      final l = plan.writes.map((w) => w.entity).whereType<Routine>().firstWhere((r) => r.id == leg);
      expect([l.anchorRoutineId, l.anchorSide, l.durationMin], [main, 'before', 120]);
    });

    test('an orphan leg (its anchor is not in the file nor local) is imported unchanged: the engine hides it', () {
      final plan = planImport(
        parseBackup(_bytes(doc([
          {'id': leg, 'title': 'يتيمة', 'day_of_week': 1, 'updated_at': '2026-01-01T00:00:00Z', 'anchor_routine_id': main, 'anchor_side': 'after'}
        ]))),
        local: const {},
      );
      expect(plan.warnings, isEmpty); // anchor_routine_id has no FK in the schema
      expect((plan.writes.single.entity as Routine).anchorRoutineId, main);
    });
  });

  test('warning texts are readable', () {
    expect(describeWarning('unknown_table:x'), contains('x'));
    expect(describeWarning('fk_nulled:routines.place_id:1'), contains('routines.place_id'));
  });

  test('the sync version columns are dropped without a notice', () {
    final row = {...Goal.create(title: 'g').toJson(), 'rev': 3, 'base_rev': null, 'write_id': 'w', 'extra': 1};
    final doc = buildBackup({'goals': [row]}, DateTime.utc(2027, 1, 2));
    final plan = planImport(parseBackup(utf8.encode(jsonEncode(doc))), local: const {}, includeSettings: false);
    expect(plan.strippedColumns, contains('extra'));
    for (final k in ['rev', 'base_rev', 'write_id']) {
      expect(plan.strippedColumns.contains(k), false);
      expect(plan.writes.single.entity.toJson().containsKey(k), false);
    }
  });
}
