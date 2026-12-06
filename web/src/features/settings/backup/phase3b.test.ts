// OWNER: Member 2 — Phase 3b backup: the two trip-leg columns (anchor_routine_id, anchor_side) are optional and round-trip.
import { describe, expect, it } from 'vitest';
import { parseBackup } from './parseBackup';
import { planImport, type Row } from './planImport';
import { columnsOf } from './tableSpec';

const U = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const T = '2026-12-01T00:00:00Z';
const file = (tables: Record<string, unknown>) => parseBackup(JSON.stringify({ format: 'yawmi-backup', version: 2, exported_at: T, tables }));
const routine = (n: number, o: Row = {}): Row => ({ id: U(n), title: `r${n}`, day_of_week: 1, start_mode: 'fixed', start_time: '08:00', end_mode: 'duration', duration_min: 30, updated_at: T, created_at: T, ...o });
const run = (tables: Record<string, unknown>) => planImport(file(tables), {}, { includeSettings: false });
const rows = (p: ReturnType<typeof run>) => p.writes.find((w) => w.table === 'routines')?.rows ?? [];

describe('Phase 3b backup columns (rule T)', () => {
  it('are known routine columns (never reported as stripped)', () => {
    expect(columnsOf('routines')).toEqual(expect.arrayContaining(['anchor_routine_id', 'anchor_side']));
    expect(run({ routines: [routine(1, { anchor_routine_id: U(2), anchor_side: 'after' })] }).stripped_columns).toEqual([]);
  });
  it('an old routine row (no anchor columns) imports unchanged: no keys are invented', () => {
    const [r] = rows(run({ routines: [routine(1)] }));
    expect(r).not.toHaveProperty('anchor_routine_id');
    expect(r).not.toHaveProperty('anchor_side');
  });
  it('a leg and its anchor round-trip; null/null is a normal routine', () => {
    const p = run({ routines: [routine(1), routine(2, { anchor_routine_id: U(1), anchor_side: 'before' }), routine(3, { anchor_routine_id: null, anchor_side: null })] });
    expect(p.preview.routines).toEqual({ new: 3, updated: 0, skipped: 0, invalid: 0 });
    expect(rows(p)[1]).toMatchObject({ anchor_routine_id: U(1), anchor_side: 'before' });
    expect(rows(p)[2]).toMatchObject({ anchor_routine_id: null, anchor_side: null });
  });
  it('a dangling anchor is kept (soft link: it is an orphan the engine hides, not an FK to null out)', () => {
    const p = run({ routines: [routine(2, { anchor_routine_id: U(99), anchor_side: 'after' })] });
    expect(p.warnings.filter((w) => w.startsWith('fk_nulled:routines.anchor'))).toEqual([]);
    expect(rows(p)[0]).toMatchObject({ anchor_routine_id: U(99), anchor_side: 'after' });
  });
  it('rows the DB check would reject are invalid: one half only, a bad side, a wrongly typed id, a routine anchored to itself', () => {
    for (const bad of [{ anchor_routine_id: U(1) }, { anchor_side: 'after' }, { anchor_routine_id: U(1), anchor_side: 'around' }, { anchor_routine_id: 'x', anchor_side: 'after' }, { anchor_routine_id: U(2), anchor_side: 'after' }]) {
      const p = run({ routines: [routine(2, bad)] });
      expect(p.preview.routines).toEqual({ new: 0, updated: 0, skipped: 0, invalid: 1 });
      expect(rows(p)).toEqual([]);
    }
  });
});
