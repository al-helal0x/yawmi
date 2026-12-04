// OWNER: Member 2 — backup import/export tests, including the shared vectors backup_sample.json / backup_import_expected.json.
import { describe, expect, it } from 'vitest';
import sample from '../../../../../contracts/test_vectors/backup_sample.json';
import expectedFile from '../../../../../contracts/test_vectors/backup_import_expected.json';
import { BackupError, parseBackup } from './parseBackup';
import { planImport, totalWrites, type LocalState, type Row } from './planImport';
import { applyImport, BATCH_SIZE, chunk } from './applyImport';
import { backupFileName, buildBackup, csvFileName, normalizeExport } from './exportBackup';
import { TABLES } from '@/shared/types/entities';

const exp = (expectedFile as any).expected;
const local = (expectedFile as any).local_state as LocalState;
const text = JSON.stringify(sample);

const U = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const file = (tables: Record<string, unknown>, version = 2) => parseBackup(JSON.stringify({ format: 'yawmi-backup', version, exported_at: '2026-12-02T10:00:00Z', tables }));
const idea = (n: number, o: Row = {}): Row => ({ id: U(n), title: `t${n}`, updated_at: '2026-12-01T00:00:00Z', created_at: '2026-11-01T00:00:00Z', ...o });
const opts = { includeSettings: false };

describe('shared vector backup_sample.json → backup_import_expected.json', () => {
  const plan = planImport(parseBackup(text), local, { includeSettings: exp.include_settings });
  it('preview counts match exactly', () => expect(plan.preview).toEqual(exp.preview));
  it('warnings match exactly (order included)', () => expect(plan.warnings).toEqual(exp.warnings));
  it('stripped_columns match exactly', () => expect(plan.stripped_columns).toEqual(exp.stripped_columns));
  it('mode / include_settings', () => { expect(plan.mode).toBe(exp.mode); expect(plan.include_settings).toBe(exp.include_settings); });
  it('writes only new + updated rows, cleaned, in FK order, never prayer_cache / user_settings', () => {
    expect(plan.writes.map((w) => [w.table, w.rows.length])).toEqual([['places', 1], ['routines', 1], ['ideas', 2]]);
    expect(totalWrites(plan)).toBe(4);
    for (const w of plan.writes) for (const r of w.rows) { expect(r).not.toHaveProperty('user_id'); expect(r).not.toHaveProperty('search'); }
    const routine = plan.writes.find((w) => w.table === 'routines')!.rows[0];
    expect(routine.place_id).toBeNull();                       // dangling FK nulled
    expect(plan.writes.find((w) => w.table === 'ideas')!.rows.map((r) => r.id)).toEqual(['00000000-0000-4000-8000-0000000000a1', '00000000-0000-4000-8000-0000000000a2']);
  });
  it('is deterministic', () => expect(planImport(parseBackup(text), local, { includeSettings: false })).toEqual(plan));
});

describe('include_settings', () => {
  it('imports user_settings when asked (new when there is none locally)', () => {
    const plan = planImport(parseBackup(text), local, { includeSettings: true });
    expect(plan.preview.user_settings).toEqual({ new: 1, updated: 0, skipped: 0, invalid: 0 });
    expect(plan.writes.some((w) => w.table === 'user_settings')).toBe(true);
    expect(plan.writes.some((w) => w.table === 'prayer_cache')).toBe(false);   // never
  });
  it('maps the file row onto the existing local settings row (unique per user) and respects updated_at', () => {
    const f = file({ user_settings: [{ id: U(900), locale: 'ar', updated_at: '2026-12-01T00:00:00Z' }] });
    const newer = planImport(f, { user_settings: [{ id: U(1), updated_at: '2026-11-01T00:00:00Z' }] }, { includeSettings: true });
    expect(newer.preview.user_settings).toEqual({ new: 0, updated: 1, skipped: 0, invalid: 0 });
    expect(newer.writes[0].rows[0].id).toBe(U(1));
    const older = planImport(f, { user_settings: [{ id: U(1), updated_at: '2026-12-05T00:00:00Z' }] }, { includeSettings: true });
    expect(older.preview.user_settings).toEqual({ new: 0, updated: 0, skipped: 1, invalid: 0 });
  });
  it('only the newest of several settings rows counts', () => {
    const f = file({ user_settings: [{ id: U(1), updated_at: '2026-01-01T00:00:00Z' }, { id: U(2), updated_at: '2026-02-01T00:00:00Z' }] });
    const p = planImport(f, {}, { includeSettings: true });
    expect(p.preview.user_settings).toEqual({ new: 1, updated: 0, skipped: 1, invalid: 0 });
    expect(p.writes[0].rows[0].id).toBe(U(2));
  });
});

describe('merge rules', () => {
  it('new / updated / skipped by updated_at (equal → skipped)', () => {
    const f = file({ ideas: [idea(1), idea(2, { updated_at: '2026-12-02T00:00:00Z' }), idea(3, { updated_at: '2026-12-01T00:00:00Z' }), idea(4, { updated_at: '2026-11-01T00:00:00Z' })] });
    const l: LocalState = { ideas: [{ id: U(2), updated_at: '2026-12-01T00:00:00Z' }, { id: U(3), updated_at: '2026-12-01T00:00:00Z' }, { id: U(4), updated_at: '2026-12-01T00:00:00Z' }] };
    expect(planImport(f, l, opts).preview.ideas).toEqual({ new: 1, updated: 1, skipped: 2, invalid: 0 });
  });
  it('a soft-deleted row in the file follows the same rules', () => {
    const f = file({ ideas: [idea(1, { deleted_at: '2026-12-01T00:00:00Z' })] });
    const p = planImport(f, { ideas: [{ id: U(1), updated_at: '2026-11-01T00:00:00Z' }] }, opts);
    expect(p.preview.ideas?.updated).toBe(1);
    expect(p.writes[0].rows[0].deleted_at).toBe('2026-12-01T00:00:00Z');
  });
  it('a repeated id inside the file: newest wins, the other is skipped', () => {
    const f = file({ ideas: [idea(1, { title: 'old', updated_at: '2026-01-01T00:00:00Z' }), idea(1, { title: 'new', updated_at: '2026-06-01T00:00:00Z' })] });
    const p = planImport(f, {}, opts);
    expect(p.preview.ideas).toEqual({ new: 1, updated: 0, skipped: 1, invalid: 0 });
    expect(p.writes[0].rows[0].title).toBe('new');
  });
  it('existingWins (CSV mode) skips any existing id regardless of time', () => {
    const f = file({ ideas: [idea(1, { updated_at: '2027-01-01T00:00:00Z' })] });
    expect(planImport(f, { ideas: [{ id: U(1), updated_at: '2026-01-01T00:00:00Z' }] }, { includeSettings: false, existingWins: true }).preview.ideas?.skipped).toBe(1);
  });
  it('v1 files (no phase-2 columns) work', () => {
    const f = file({ events: [{ id: U(5), title: 'e', starts_at: '2026-11-15T10:00:00Z', ends_at: '2026-11-15T11:00:00Z', updated_at: '2026-12-01T00:00:00Z' }] }, 1);
    const p = planImport(f, {}, opts);
    expect(p.preview.events?.new).toBe(1);
    expect(p.writes[0].rows[0]).not.toHaveProperty('anchor_prayer');
  });
});

describe('row validation', () => {
  const bad = (rows: Row[]) => planImport(file({ ideas: rows }), {}, opts).preview.ideas!;
  it('missing / malformed id, missing title → invalid', () => {
    expect(bad([{ title: 'x', updated_at: '2026-01-01T00:00:00Z' }, idea(1, { id: 'not-a-uuid' }), idea(2, { title: undefined }), idea(3, { title: null })]).invalid).toBe(4);
  });
  it('unknown enum, wrong type, invalid date → invalid', () => {
    expect(bad([idea(1, { kind: 'banana' }), idea(2, { priority: 'high' }), idea(3, { updated_at: 'yesterday' }), idea(4, { tags: 'a,b' }), idea(5, { pinned: 'yes' }), idea(6, { remind_date: '2026-13-45' })]).invalid).toBe(6);
  });
  it('valid optional values pass (null where nullable)', () => {
    expect(bad([idea(1, { body: null, remind_at: null, link_url: null, remind_prayer: 'fajr', remind_offset_min: -30, remind_date: '2026-12-03', tags: ['a'], meta: { x: 1 } })])).toEqual({ new: 1, updated: 0, skipped: 0, invalid: 0 });
  });
  it('null in a NOT NULL column (kind) → invalid; rows that are not objects → invalid', () => {
    expect(bad([idea(1, { kind: null }), 'x' as unknown as Row, null as unknown as Row]).invalid).toBe(3);
  });
  it('an invalid row never stops the import of the others', () => {
    const c = bad([idea(1), idea(2, { kind: 'zzz' }), idea(3)]);
    expect(c).toEqual({ new: 2, updated: 0, skipped: 0, invalid: 1 });
  });
  it('unknown columns are reported once, first-seen order', () => {
    const p = planImport(file({ ideas: [idea(1, { zeta: 1, user_id: 'x' }), idea(2, { zeta: 2, search: 'y', alpha: 1 })] }), {}, opts);
    expect(p.stripped_columns).toEqual(['zeta', 'user_id', 'search', 'alpha']);
  });
});

describe('foreign keys', () => {
  it('kept when the target is in the file or already local, nulled (with a counted warning) otherwise', () => {
    const f = file({
      places: [{ id: U(10), name: 'p', latitude: 1, longitude: 2, updated_at: '2026-12-01T00:00:00Z' }],
      routines: [
        { id: U(20), title: 'a', day_of_week: 1, place_id: U(10), updated_at: '2026-12-01T00:00:00Z' },   // in file
        { id: U(21), title: 'b', day_of_week: 1, place_id: U(11), updated_at: '2026-12-01T00:00:00Z' },   // local
        { id: U(22), title: 'c', day_of_week: 1, place_id: U(99), updated_at: '2026-12-01T00:00:00Z' },   // missing
        { id: U(23), title: 'd', day_of_week: 1, place_id: U(98), companion_goal_id: U(97), updated_at: '2026-12-01T00:00:00Z' },
      ],
    });
    const p = planImport(f, { places: [{ id: U(11), updated_at: '2026-01-01T00:00:00Z' }] }, opts);
    const rows = p.writes.find((w) => w.table === 'routines')!.rows;
    expect(rows.map((r) => r.place_id)).toEqual([U(10), U(11), null, null]);
    expect(rows[3].companion_goal_id).toBeNull();
    expect(p.warnings).toEqual(['fk_nulled:routines.place_id:2', 'fk_nulled:routines.companion_goal_id:1']);
  });
  it('a reference to a row that is invalid in the file counts as missing', () => {
    const f = file({ places: [{ id: U(10), updated_at: '2026-12-01T00:00:00Z' }], routines: [{ id: U(20), title: 'a', day_of_week: 1, place_id: U(10), updated_at: '2026-12-01T00:00:00Z' }] });
    expect(planImport(f, {}, opts).warnings).toEqual(['fk_nulled:routines.place_id:1']);
  });
});

describe('parseBackup (rule 1)', () => {
  const code = (fn: () => unknown) => { try { fn(); return null; } catch (e) { return e instanceof BackupError ? e.code : 'other'; } };
  it('rejects bad input without throwing anything else', () => {
    expect(code(() => parseBackup('{nope'))).toBe('invalid_json');
    expect(code(() => parseBackup('[]'))).toBe('bad_format');
    expect(code(() => parseBackup(JSON.stringify({ format: 'other', version: 2, tables: {} })))).toBe('bad_format');
    expect(code(() => parseBackup(JSON.stringify({ format: 'yawmi-backup', version: 2 })))).toBe('bad_format');
    expect(code(() => parseBackup(JSON.stringify({ format: 'yawmi-backup', version: 2, tables: [] })))).toBe('bad_format');
    expect(code(() => parseBackup(JSON.stringify({ format: 'yawmi-backup', version: 3, tables: {} })))).toBe('too_new');
    expect(code(() => parseBackup(JSON.stringify({ format: 'yawmi-backup', version: '2', tables: {} })))).toBe('bad_version');
    expect(code(() => parseBackup(JSON.stringify({ format: 'yawmi-backup', version: 0, tables: {} })))).toBe('bad_version');
    expect(code(() => parseBackup('{}', 20 * 1024 * 1024 + 1))).toBe('too_large');
  });
  it('accepts versions 1 and 2, and a BOM', () => {
    expect(parseBackup('\uFEFF' + JSON.stringify({ format: 'yawmi-backup', version: 1, tables: {} })).version).toBe(1);
    expect(parseBackup(JSON.stringify({ format: 'yawmi-backup', version: 2, exported_at: 'x', tables: {} })).version).toBe(2);
  });
  it('error messages are Arabic', () => {
    try { parseBackup('{nope'); } catch (e) { expect((e as Error).message).toMatch(/[\u0600-\u06FF]/); }
  });
  it('a table that is not an array is reported and ignored', () => {
    const p = planImport(file({ ideas: { a: 1 }, places: [] }), {}, opts);
    expect(p.warnings).toEqual(['invalid_table:ideas']);
    expect(p.preview.ideas).toBeUndefined();
  });
});

describe('applyImport', () => {
  const big = (n: number): Row[] => Array.from({ length: n }, (_, i) => idea(i + 1));
  it('writes tables in FK order in batches of ≤ 500 and reports progress', async () => {
    const plan = planImport(file({ ideas: big(1200), places: [{ id: U(5000), name: 'p', latitude: 1, longitude: 2, updated_at: '2026-12-01T00:00:00Z' }] }), {}, opts);
    const calls: [string, number][] = [];
    const prog: number[] = [];
    const r = await applyImport(plan, { upsertBatch: async (t, rows) => { calls.push([t, rows.length]); }, onProgress: (d) => prog.push(d) });
    expect(calls).toEqual([['places', 1], ['ideas', 500], ['ideas', 500], ['ideas', 200]]);
    expect(Math.max(...calls.map((c) => c[1]))).toBeLessThanOrEqual(BATCH_SIZE);
    expect(prog[0]).toBe(0); expect(prog[prog.length - 1]).toBe(1201);
    expect(r).toMatchObject({ completed: true, written: { places: 1, ideas: 1200 } });
    expect(r.preview.ideas?.new).toBe(1200);
  });
  it('stops at the first failing batch and says where', async () => {
    const plan = planImport(file({ ideas: big(600), places: [{ id: U(5000), name: 'p', latitude: 1, longitude: 2, updated_at: '2026-12-01T00:00:00Z' }] }), {}, opts);
    let n = 0;
    const r = await applyImport(plan, { upsertBatch: async () => { if (++n === 3) throw new Error('boom'); } });
    expect(r).toMatchObject({ completed: false, failedTable: 'ideas', error: 'boom', written: { places: 1, ideas: 500 } });
  });
  it('an empty plan completes with nothing written', async () => {
    const r = await applyImport(planImport(file({}), {}, opts), { upsertBatch: async () => { throw new Error('should not be called'); } });
    expect(r).toMatchObject({ completed: true, written: {} });
  });
  it('chunk helper', () => { expect(chunk([1, 2, 3, 4, 5], 2)).toEqual([[1, 2], [3, 4], [5]]); expect(chunk([], 3)).toEqual([]); });
});

describe('export helpers', () => {
  it('buildBackup contains all 11 tables, format and version 2', () => {
    const b = buildBackup({ ideas: [idea(1)] }, new Date('2026-12-02T10:00:00Z'));
    expect(b).toMatchObject({ format: 'yawmi-backup', version: 2, exported_at: '2026-12-02T10:00:00.000Z' });
    expect(Object.keys(b.tables)).toEqual([...TABLES]);
    expect(b.tables.ideas).toHaveLength(1);
    expect(b.tables.places).toEqual([]);
  });
  it('the export file parses back through parseBackup', () => {
    expect(parseBackup(JSON.stringify(buildBackup({ ideas: [idea(1)] }))).version).toBe(2);
  });
  it('normalizeExport adds format/version to an older export-data response and keeps unknown tables', () => {
    const b = normalizeExport({ exported_at: '2026-12-01T00:00:00Z', tables: { ideas: [idea(1)], extra: [{ id: 'x' }] } });
    expect(b).toMatchObject({ format: 'yawmi-backup', version: 2, exported_at: '2026-12-01T00:00:00Z' });
    expect(b.tables.places).toEqual([]);
    expect(b.tables.extra).toHaveLength(1);
    expect(() => normalizeExport({})).toThrow();
    expect(normalizeExport(JSON.stringify({ tables: {} })).version).toBe(2);
  });
  it('file names follow the contract', () => {
    const d = new Date(2026, 11, 2, 9, 5);
    expect(backupFileName(d)).toBe('yawmi-backup-20261202-0905.json');
    expect(csvFileName('ideas', d)).toBe('yawmi-ideas-20261202.csv');
  });
  it('export → import round trip in a fresh session restores everything', () => {
    const rows = { ideas: [idea(1), idea(2)], places: [{ id: U(10), name: 'p', kind: 'home', latitude: 1, longitude: 2, radius_m: 150, updated_at: '2026-12-01T00:00:00Z', created_at: '2026-12-01T00:00:00Z', deleted_at: null }] };
    const plan = planImport(parseBackup(JSON.stringify(buildBackup(rows))), {}, { includeSettings: true });
    expect(plan.preview.ideas).toEqual({ new: 2, updated: 0, skipped: 0, invalid: 0 });
    expect(plan.preview.places).toEqual({ new: 1, updated: 0, skipped: 0, invalid: 0 });
    expect(plan.warnings).toEqual([]);
  });
});

import { describeWarning } from './strings';
describe('describeWarning', () => {
  it('translates machine warnings to Arabic', () => {
    expect(describeWarning('unknown_table:mystery_table')).toContain('mystery_table');
    expect(describeWarning('fk_nulled:routines.place_id:3')).toMatch(/^3 .*الروتين.*place_id/);
    expect(describeWarning('csv_ignored_column:mood')).toContain('mood');
    expect(describeWarning('whatever')).toBe('whatever');
  });
});
