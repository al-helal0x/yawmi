// OWNER: Member 2 — CSV export/import tests.
import { describe, expect, it } from 'vitest';
import { csvToIdeasBackup, derivedId, detectDelimiter, guardCell, parseCsv, parseTags, tableToCsv, toCsv, unguardCell } from './csv';
import { planImport, UUID_RE, type Row } from './planImport';
import { columnsOf } from './tableSpec';

const U = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const plan = (r: ReturnType<typeof csvToIdeasBackup>, local = {}) => planImport(r.backup, local, { includeSettings: false, existingWins: true });

describe('toCsv / parseCsv', () => {
  it('starts with a BOM, uses CRLF, header = column names', () => {
    const t = toCsv(['a', 'b'], [{ a: 1, b: 'x' }]);
    expect(t.startsWith('\uFEFF')).toBe(true);
    expect(t).toBe('\uFEFFa,b\r\n1,x\r\n');
  });
  it('quotes commas, quotes and newlines; null → empty; arrays → a;b; objects → JSON', () => {
    const t = toCsv(['a', 'b', 'c', 'd', 'e'], [{ a: 'x, y', b: 'say "hi"', c: 'l1\nl2', d: ['t1', 't2'], e: { k: 1 } }, { a: null }]);
    const rows = parseCsv(t);
    expect(rows[1]).toEqual(['x, y', 'say "hi"', 'l1\nl2', 't1;t2', '{"k":1}']);
    expect(rows[2]).toEqual(['', '', '', '', '']);
  });
  it('round-trips arbitrary text incl. Arabic', () => {
    const vals = ['مرحبا، عالم', 'a"b', ' lead', 'trail ', '', 'line\r\nbreak'];
    const rows = parseCsv(toCsv(['v'], vals.map((v) => ({ v }))));
    expect(rows.slice(1).map((r) => r[0])).toEqual(vals.map((v) => v.replace('\r\n', '\r\n')));
  });
  it('parses LF, CRLF, CR and no trailing newline', () => {
    expect(parseCsv('a,b\n1,2')).toEqual([['a', 'b'], ['1', '2']]);
    expect(parseCsv('a,b\r\n1,2\r\n')).toEqual([['a', 'b'], ['1', '2']]);
    expect(parseCsv('a,b\r1,2')).toEqual([['a', 'b'], ['1', '2']]);
    expect(parseCsv('')).toEqual([]);
  });
  it('keeps empty fields and quoted empty strings', () => {
    expect(parseCsv('a,b,c\n,"",x')).toEqual([['a', 'b', 'c'], ['', '', 'x']]);
  });
  it('detects ; delimited files (Excel locales)', () => {
    expect(detectDelimiter('title;body\n')).toBe(';');
    expect(detectDelimiter('title,body\n')).toBe(',');
    expect(parseCsv('title;body\nx;y', ';')).toEqual([['title', 'body'], ['x', 'y']]);
  });
  it('formula-looking text is neutralised on export and restored on import', () => {
    for (const s of ['=SUM(A1)', '+1+1', '@cmd', '- item', '-x']) {
      expect(guardCell(s).startsWith("'")).toBe(true);
      expect(unguardCell(guardCell(s))).toBe(s);
    }
    expect(guardCell('-5')).toBe('-5');            // plain negative numbers are left alone
    expect(guardCell('hello')).toBe('hello');
    expect(unguardCell("'hello")).toBe("'hello");  // a normal leading apostrophe is data
  });
});

describe('tableToCsv', () => {
  it('uses the table columns in order, no user_id/search, and skips soft-deleted rows', () => {
    const cols = columnsOf('ideas');
    expect(cols.slice(0, 4)).toEqual(['id', 'created_at', 'updated_at', 'deleted_at']);
    expect(cols).not.toContain('user_id');
    expect(cols).not.toContain('search');
    const t = tableToCsv('ideas', [{ id: U(1), title: 'a' }, { id: U(2), title: 'b', deleted_at: '2026-01-01T00:00:00Z' }]);
    const rows = parseCsv(t);
    expect(rows[0]).toEqual(cols);
    expect(rows).toHaveLength(2);
    expect(rows[1][cols.indexOf('title')]).toBe('a');
  });
  it('every table exports a header', () => {
    for (const t of ['user_settings', 'places', 'goals', 'routines', 'events', 'trips', 'sleep_logs', 'activities', 'journal_entries', 'ideas', 'prayer_cache'] as const) {
      expect(parseCsv(tableToCsv(t, []))[0]).toEqual(columnsOf(t));
    }
  });
});

describe('ideas CSV import', () => {
  const csv = 'title,body,kind,status,tags,link_url\r\nفكرة 1,نص,book,active,"a;b",https://x.y\r\nفكرة 2,,,,,\r\n';
  it('maps the documented columns', () => {
    const r = csvToIdeasBackup(csv);
    const rows = r.backup.tables.ideas as Row[];
    expect(rows).toHaveLength(2);
    expect(rows[0]).toMatchObject({ title: 'فكرة 1', body: 'نص', kind: 'book', status: 'active', tags: ['a', 'b'], link_url: 'https://x.y', source: 'typed' });
    expect(rows[1]).toMatchObject({ title: 'فكرة 2', body: null, tags: [], link_url: null });
    expect(rows[1].kind).toBeUndefined();            // DB default
    expect(plan(r).preview.ideas).toEqual({ new: 2, updated: 0, skipped: 0, invalid: 0 });
  });
  it('works with a BOM and ; delimiters', () => {
    const r = csvToIdeasBackup('\uFEFFtitle;body\nx;y');
    expect((r.backup.tables.ideas as Row[])[0]).toMatchObject({ title: 'x', body: 'y' });
  });
  it('row without a title or with an unknown kind/status is invalid (counted, not written)', () => {
    const r = csvToIdeasBackup('title,kind,status\n,book,\nok,banana,\nok2,,zzz\nfine,plan,done\n');
    expect(r.invalidRows).toBe(3);
    const p = plan(r);
    expect(p.preview.ideas).toEqual({ new: 1, updated: 0, skipped: 0, invalid: 3 });
    expect(p.writes[0].rows[0].title).toBe('fine');
  });
  it('blank lines are ignored; unknown columns are reported', () => {
    const r = csvToIdeasBackup('title,mood\nx,5\n\n,\n');
    expect(r.warnings).toEqual(['csv_ignored_column:mood']);
    expect(r.backup.tables.ideas).toHaveLength(1);
  });
  it('no title column / empty file → nothing to import', () => {
    expect(csvToIdeasBackup('name,body\nx,y').warnings).toEqual(['csv_no_title_column']);
    expect(csvToIdeasBackup('').warnings).toEqual(['csv_empty']);
    expect(plan(csvToIdeasBackup('name\nx')).preview.ideas).toEqual({ new: 0, updated: 0, skipped: 0, invalid: 0 });
  });
  it('importing the same file twice does not duplicate (derived ids; existing rows are skipped)', () => {
    const first = csvToIdeasBackup(csv, new Date('2026-12-01T00:00:00Z'));
    const ids = (first.backup.tables.ideas as Row[]).map((r) => r.id as string);
    expect(ids.every((i) => UUID_RE.test(i))).toBe(true);
    const second = csvToIdeasBackup(csv, new Date('2026-12-05T00:00:00Z'));
    expect((second.backup.tables.ideas as Row[]).map((r) => r.id)).toEqual(ids);
    expect(plan(second, { ideas: ids.map((id) => ({ id, updated_at: '2026-12-01T00:00:00Z' })) }).preview.ideas).toEqual({ new: 0, updated: 0, skipped: 2, invalid: 0 });
  });
  it('derivedId is deterministic and distinguishes notes', () => {
    expect(derivedId('a')).toBe(derivedId('a'));
    expect(derivedId('a')).not.toBe(derivedId('b'));
    expect(UUID_RE.test(derivedId('x'))).toBe(true);
  });
  it('an exported ideas.csv re-imports with its ids and updated_at (merge rules still apply)', () => {
    const exported = tableToCsv('ideas', [{ id: U(7), created_at: '2026-11-01T00:00:00Z', updated_at: '2026-11-02T00:00:00Z', title: 'x, y', body: 'b', kind: 'task', status: 'inbox', priority: 2, tags: ['t1', 't2'], source: 'voice', pinned: true, meta: { a: 1 } }]);
    const r = csvToIdeasBackup(exported);
    const row = (r.backup.tables.ideas as Row[])[0];
    expect(row).toMatchObject({ id: U(7), title: 'x, y', kind: 'task', tags: ['t1', 't2'], priority: 2, pinned: true, updated_at: '2026-11-02T00:00:00Z' });
    expect(planImport(r.backup, {}, { includeSettings: false }).preview.ideas?.new).toBe(1);
  });
  it('parseTags', () => {
    expect(parseTags('a; b ,c، d|e')).toEqual(['a', 'b', 'c', 'd', 'e']);
    expect(parseTags('["x","y"]')).toEqual(['x', 'y']);
    expect(parseTags('a;a')).toEqual(['a']);
    expect(parseTags('')).toEqual([]);
  });
});
