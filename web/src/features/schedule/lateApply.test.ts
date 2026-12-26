// OWNER: Member 2 — 2-c acceptance: nothing is written before «طبّق», no routine changes, one «تراجع» restores everything.
import { describe, expect, it } from 'vitest';
import type { CalEvent, Routine } from '@/shared/types/entities';
import { defaultSettings } from '@/features/settings/useSettings';
import { hhmmOn } from '@/shared/lib/time';
import { buildDay } from './engine/buildDay';
import { applyLate, lateRows, undoLate } from './lateApply';
import type { EventStore } from './nowActions';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const SUN = '2026-11-15';
const review: Routine = {
  ...base, id: 'review', title: 'مراجعة', kind: 'other', day_of_week: 1, sort_order: 1, start_mode: 'fixed', start_time: '10:00', start_prayer: null, start_offset_min: 0,
  end_mode: 'fixed', end_time: '11:00', end_prayer: null, end_offset_min: 0, duration_min: null, place_id: null, companion_goal_id: null, color: null, active: true,
  days_mask: 127, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null,
};
const solo: CalEvent = {
  ...base, id: 'solo', title: 'موعد', kind: 'other', starts_at: hhmmOn(SUN, '12:00').toISOString(), ends_at: hhmmOn(SUN, '12:30').toISOString(),
  status: 'planned', place_id: null, routine_id: null, notes: null, is_exception: false, anchor_prayer: null, anchor_offset_min: 0,
  actual_start_at: null, actual_end_at: null, from_place_id: null, to_place_id: null,
};
const settings = defaultSettings();
const dayOf = (events: CalEvent[]) => buildDay(SUN, [review], events, undefined, settings);
const ctx = { dateISO: SUN, routines: [review], events: [solo], prayer: undefined, settings };
const hm = (iso: string) => new Date(iso).toTimeString().slice(0, 5);

function memory(failOn?: string) {
  const rows: CalEvent[] = [{ ...solo }];
  let writes = 0;
  const store: EventStore = {
    save: async (row) => {
      const id = row.id ?? 'new';
      if (id === failOn) throw new Error('x');
      writes++;
      const i = rows.findIndex((r) => r.id === id);
      const merged = { ...base, ...(i >= 0 ? rows[i] : {}), ...row, id } as CalEvent;
      if (i >= 0) rows[i] = merged; else rows.push(merged);
      return merged;
    },
    remove: async (id) => { writes++; const r = rows.find((x) => x.id === id); if (r) r.deleted_at = 'now'; },
  };
  return { rows, store, writes: () => writes };
}

const rowsNow = (toggled = new Set<string>()) => lateRows(dayOf([solo]).blocks, [solo], SUN, toggled);
const changesFor = () => {
  const r = rowsNow();
  const id = (title: string) => r.find((x) => x.block.title === title)!.id;
  return [{ id: id('مراجعة'), start: 615, end: 675 }, { id: id('موعد'), start: 735, end: 765 }];
};

describe('lateRows', () => {
  it('a routine study block is flexible, a one-off event is fixed, and both can be flipped', () => {
    const r = rowsNow();
    expect(r.map((x) => [x.block.title, x.start, x.end, x.fixed])).toEqual([['مراجعة', 600, 660, false], ['موعد', 720, 750, true]]);
    expect(rowsNow(new Set(r.map((x) => x.id))).map((x) => x.fixed)).toEqual([true, false]);
  });
});

describe('applyLate / undoLate', () => {
  it('writes day exceptions only when applied, and leaves the routine as it was', async () => {
    const m = memory();
    const before = JSON.stringify(review);
    const rows = rowsNow();
    const changes = changesFor();
    expect(m.writes()).toBe(0);
    expect(await applyLate(rows, changes, ctx, m.store)).toHaveLength(2);
    expect(dayOf(m.rows).blocks.map((b) => [b.title, hm(b.start), hm(b.end)])).toEqual([['مراجعة', '10:15', '11:15'], ['موعد', '12:15', '12:45']]);
    expect(JSON.stringify(review)).toBe(before);
  });

  it('one undo restores the whole day', async () => {
    const m = memory();
    const undos = await applyLate(rowsNow(), changesFor(), ctx, m.store);
    expect(await undoLate(undos!, m.store)).toEqual([]);
    expect(m.rows.find((r) => r.id === 'solo')).toEqual(solo);
    expect(dayOf(m.rows).blocks).toEqual(dayOf([solo]).blocks);
  });

  it('a failed second save takes the first one back', async () => {
    const m = memory('solo');
    expect(await applyLate(rowsNow(), changesFor(), ctx, m.store)).toBeNull();
    expect(dayOf(m.rows).blocks).toEqual(dayOf([solo]).blocks);
  });
});
