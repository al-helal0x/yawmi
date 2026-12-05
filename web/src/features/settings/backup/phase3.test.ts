// OWNER: Member 2 (half A) — Phase 3 backup columns are optional: old files import as before, new ones round-trip.
import { describe, expect, it } from 'vitest';
import { parseBackup } from './parseBackup';
import { planImport, type Row } from './planImport';
import { columnsOf } from './tableSpec';
import { buildBackup } from './exportBackup';

const U = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const T = '2026-12-01T00:00:00Z';
const file = (tables: Record<string, unknown>) => parseBackup(JSON.stringify({ format: 'yawmi-backup', version: 2, exported_at: T, tables }));
const routine = (n: number, o: Row = {}): Row => ({
  id: U(n), title: `r${n}`, day_of_week: 1, start_mode: 'fixed', start_time: '08:00', end_mode: 'duration', duration_min: 30, updated_at: T, created_at: T, ...o,
});
const run = (tables: Record<string, unknown>, includeSettings = false) => planImport(file(tables), {}, { includeSettings });
const rowsOf = (p: ReturnType<typeof run>, table: string) => p.writes.find((w) => w.table === table)?.rows ?? [];

describe('Phase 3 backup columns', () => {
  it('are known columns on routines / events / user_settings (never reported as stripped)', () => {
    expect(columnsOf('routines')).toEqual(expect.arrayContaining(['days_mask', 'day_overrides', 'from_place_id', 'to_place_id', 'margin_min', 'learn']));
    expect(columnsOf('events')).toEqual(expect.arrayContaining(['actual_start_at', 'actual_end_at', 'from_place_id', 'to_place_id']));
    expect(columnsOf('user_settings')).toEqual(expect.arrayContaining(['bedtime_prayer', 'bedtime_offset_min', 'wake_prayer', 'wake_offset_min', 'trip_margin_min']));
    const p = run({ routines: [routine(1, { days_mask: 65, learn: false })] });
    expect(p.stripped_columns).toEqual([]);
  });

  it('an old routine row (no Phase 3 columns) imports unchanged: no new keys are invented, the DB defaults apply', () => {
    const p = run({ routines: [routine(1)] });
    expect(p.preview.routines).toEqual({ new: 1, updated: 0, skipped: 0, invalid: 0 });
    const r = rowsOf(p, 'routines')[0];
    for (const k of ['days_mask', 'day_overrides', 'from_place_id', 'to_place_id', 'margin_min', 'learn']) expect(r).not.toHaveProperty(k);
  });

  it('new routine columns round-trip, including day_overrides and a null mask / margin', () => {
    const ov = { '1': { end_time: '14:45' }, '5': { active: false } };
    const p = run({ routines: [routine(1, { days_mask: 65, day_overrides: ov, margin_min: 10, learn: false }), routine(2, { days_mask: null, margin_min: null })] });
    const [a, b] = rowsOf(p, 'routines');
    expect(a).toMatchObject({ days_mask: 65, day_overrides: ov, margin_min: 10, learn: false });
    expect(b).toMatchObject({ days_mask: null, margin_min: null });
  });

  it('dangling from/to place ids are nulled (like place_id); existing ones are kept; the row stays valid', () => {
    const place = { id: U(50), name: 'p', latitude: 1, longitude: 2, updated_at: T, created_at: T };
    const p = run({ places: [place], routines: [routine(1, { from_place_id: U(50), to_place_id: U(99) })] });
    expect(p.preview.routines).toEqual({ new: 1, updated: 0, skipped: 0, invalid: 0 });
    expect(rowsOf(p, 'routines')[0]).toMatchObject({ from_place_id: U(50), to_place_id: null });
    const ev = run({ places: [place], events: [{ id: U(7), title: 'e', starts_at: T, ends_at: T, updated_at: T, created_at: T, from_place_id: U(50), to_place_id: U(98) }] });
    expect(rowsOf(ev, 'events')[0]).toMatchObject({ from_place_id: U(50), to_place_id: null });
  });

  it('wrongly typed Phase 3 values make the row invalid (counted, never written)', () => {
    for (const bad of [{ days_mask: 1.5 }, { learn: 'yes' }, { day_overrides: [] }, { day_overrides: 'x' }, { margin_min: '5' }]) {
      const p = run({ routines: [routine(1, bad)] });
      expect(p.preview.routines).toEqual({ new: 0, updated: 0, skipped: 0, invalid: 1 });
      expect(rowsOf(p, 'routines')).toEqual([]);
    }
  });

  it('events: actual_* are optional timestamps', () => {
    const ev = (o: Row): Row => ({ id: U(7), title: 'e', starts_at: T, ends_at: T, updated_at: T, created_at: T, ...o });
    expect(rowsOf(run({ events: [ev({ actual_start_at: null, actual_end_at: '2026-12-01T20:07:00Z' })] }), 'events')[0]).toMatchObject({ actual_start_at: null, actual_end_at: '2026-12-01T20:07:00Z' });
    expect(run({ events: [ev({ actual_end_at: 'not a date' })] }).preview.events).toEqual({ new: 0, updated: 0, skipped: 0, invalid: 1 });
  });

  it('user_settings: prayer-anchored sleep columns and trip margin (only with include_settings)', () => {
    const s = (o: Row): Row => ({ id: U(1), updated_at: T, created_at: T, ...o });
    const ok = run({ user_settings: [s({ bedtime_prayer: 'isha', bedtime_offset_min: 90, wake_prayer: 'fajr', wake_offset_min: -10, trip_margin_min: 20 })] }, true);
    expect(rowsOf(ok, 'user_settings')[0]).toMatchObject({ bedtime_prayer: 'isha', bedtime_offset_min: 90, wake_prayer: 'fajr', wake_offset_min: -10, trip_margin_min: 20 });
    expect(rowsOf(run({ user_settings: [s({ bedtime_prayer: null, wake_prayer: null })] }, true), 'user_settings')[0]).toMatchObject({ bedtime_prayer: null, wake_prayer: null });
    expect(run({ user_settings: [s({ wake_prayer: 'zuhr' })] }, true).preview.user_settings?.invalid).toBe(1);
    expect(rowsOf(run({ user_settings: [s({ trip_margin_min: 20 })] }, false), 'user_settings')).toEqual([]);
  });

  it('export keeps the new columns untouched (buildBackup passes rows through)', () => {
    const row = routine(1, { days_mask: 127, day_overrides: { '2': { active: false } }, learn: true });
    expect(buildBackup({ routines: [row] }).tables.routines[0]).toEqual(row);
  });
});
