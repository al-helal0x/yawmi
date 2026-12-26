// OWNER: Member 2 — 2-a acceptance: «تراجع» puts the rows back as they were.
import { describe, expect, it } from 'vitest';
import type { CalEvent, Routine } from '@/shared/types/entities';
import { defaultSettings } from '@/features/settings/useSettings';
import { hhmmOn } from '@/shared/lib/time';
import { buildDay } from './engine/buildDay';
import { applyNowAction, currentRoutineBlock, undoNowAction, type EventStore, type NowAction } from './nowActions';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const SUN = '2026-11-15';
const uni: Routine = {
  ...base, id: 'uni', title: 'الجامعة', kind: 'university', day_of_week: 1, sort_order: 1, start_mode: 'fixed', start_time: '08:35', start_prayer: null, start_offset_min: 0,
  end_mode: 'fixed', end_time: '13:30', end_prayer: null, end_offset_min: 0, duration_min: null, place_id: 'p1', companion_goal_id: null, color: null, active: true,
  days_mask: 65, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null,
};
const planned: CalEvent = {
  ...base, id: 'e1', title: 'الجامعة', kind: 'university', starts_at: hhmmOn(SUN, '09:00').toISOString(), ends_at: hhmmOn(SUN, '12:00').toISOString(),
  status: 'planned', place_id: null, routine_id: 'uni', notes: 'ملاحظة', is_exception: true,
  actual_start_at: null, actual_end_at: null, from_place_id: null, to_place_id: null,
};
const actions: NowAction[] = [{ type: 'finishNow', now: hhmmOn(SUN, '11:00') }, { type: 'skip' }];
const settings = defaultSettings();
const dayOf = (events: CalEvent[]) => buildDay(SUN, [uni], events, undefined, settings);
const input = (events: CalEvent[]) => ({ routine: uni, dateISO: SUN, routines: [uni], events, prayer: undefined, settings });

/** Same merge and soft-delete behaviour as the demo store of useTable. */
function memory(initial: CalEvent[]) {
  const rows: CalEvent[] = initial.map((r) => ({ ...r }));
  const store: EventStore = {
    save: async (row) => {
      const id = row.id ?? 'new';
      const i = rows.findIndex((r) => r.id === id);
      const merged = { ...base, ...(i >= 0 ? rows[i] : {}), ...row, id } as CalEvent;
      if (i >= 0) rows[i] = merged; else rows.push(merged);
      return merged;
    },
    remove: async (id) => { const r = rows.find((x) => x.id === id); if (r) r.deleted_at = 'now'; },
  };
  return { rows, store };
}

describe('now card actions and undo', () => {
  it.each(actions)('$type then undo: the added row is soft-deleted and the day is as before', async (action) => {
    const { rows, store } = memory([]);
    const res = await applyNowAction(input([]), action, store);
    expect(res.ok).toBe(true);
    if (!res.ok) return;
    expect(rows).toHaveLength(1);
    expect(await undoNowAction(res.undo, store)).toBe(true);
    expect(rows[0].deleted_at).not.toBeNull();
    expect(dayOf(rows).blocks).toEqual(dayOf([]).blocks);
    expect(dayOf(rows).skipped).toEqual([]);
  });

  it.each(actions)('$type on an edited day then undo: the old values come back', async (action) => {
    const { rows, store } = memory([planned]);
    const res = await applyNowAction(input([planned]), action, store);
    expect(res.ok).toBe(true);
    if (!res.ok) return;
    expect(rows).toHaveLength(1);
    expect(rows[0].status).not.toBe('planned');
    expect(await undoNowAction(res.undo, store)).toBe(true);
    // The action also writes the two anchor fields; a row that lacked them gets the database defaults.
    expect(rows[0]).toEqual({ ...planned, anchor_prayer: null, anchor_offset_min: 0 });
  });

  it('a failed save writes nothing and offers no undo; a failed undo reports false', async () => {
    const broken: EventStore = { save: async () => { throw new Error('x'); }, remove: async () => { throw new Error('x'); } };
    expect(await applyNowAction(input([]), { type: 'skip' }, broken)).toEqual({ ok: false, error: 'save_failed' });
    expect(await undoNowAction({ added: 'new' }, broken)).toBe(false);
  });

  it('offers the actions only while a routine block runs and is not done', async () => {
    const at = (hm: string, events: CalEvent[] = []) => currentRoutineBlock(dayOf(events).blocks, events, hhmmOn(SUN, hm), SUN);
    expect(at('10:00')?.routineId).toBe('uni');
    expect(at('08:00')).toBeNull();
    expect(at('13:30')).toBeNull();
    expect(at('10:00', [{ ...planned, status: 'done' }])).toBeNull();
    expect(at('10:00', [{ ...planned, routine_id: null, is_exception: false, id: 'solo' }])?.routineId).toBe('uni');
  });
});
