// OWNER: Member 2 — tests for routine/event draft logic.
import { describe, expect, it } from 'vitest';
import { copyPayloads, draftFromRoutine, draftToPayload, emptyDraft, moveItem, nextSortOrder, reorderUpdates, sortRoutines, validateDraft } from './routineDraft';
import { draftFromBlock, emptyEventDraft, endsNextDay, eventDraftToPayload, validateEventDraft } from './eventDraft';
import type { Routine } from '@/shared/types/entities';
import type { ResolvedBlock } from '@/shared/types/engine';

const base = { user_id: 'u', created_at: '2026-01-01', updated_at: '', deleted_at: null };
const R = (o: Partial<Routine> & { id: string }): Routine => ({
  ...base, title: o.id, kind: 'other', day_of_week: 7, sort_order: 1, start_mode: 'fixed', start_time: '08:00', start_prayer: null, start_offset_min: 0,
  end_mode: 'fixed', end_time: '09:00', end_prayer: null, end_offset_min: 0, duration_min: null, place_id: null, companion_goal_id: null, color: null, active: true,
  days_mask: null, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null, ...o,
});

describe('routine draft', () => {
  it('validates required fields per mode', () => {
    const d = { ...emptyDraft(7), title: '  ' };
    expect(Object.keys(validateDraft(d))).toEqual(expect.arrayContaining(['title', 'start_time']));
    expect(validateDraft({ ...emptyDraft(7), title: 'x', start_time: '08:00', duration_min: '0' }).duration_min).toBeTruthy();
    expect(validateDraft({ ...emptyDraft(7), title: 'x', start_time: '08:00', duration_min: '30' })).toEqual({});
    expect(validateDraft({ ...emptyDraft(7), title: 'x', start_mode: 'after_previous', end_mode: 'fixed', end_time: '' }).end_time).toBeTruthy();
    expect(validateDraft({ ...emptyDraft(7), title: 'x', start_mode: 'prayer_relative', start_offset: '-5', duration_min: '5' }).start_offset).toBeTruthy();
  });

  it('payload nulls fields that do not apply and signs prayer offsets', () => {
    const p = draftToPayload({ ...emptyDraft(7), title: ' قهوة ', start_mode: 'prayer_relative', start_prayer: 'fajr', start_dir: 'after', start_offset: '20', end_mode: 'duration', duration_min: '5' }, 3);
    expect(p).toMatchObject({ title: 'قهوة', sort_order: 3, start_mode: 'prayer_relative', start_time: null, start_prayer: 'fajr', start_offset_min: 20, end_mode: 'duration', end_time: null, end_prayer: null, end_offset_min: 0, duration_min: 5 });
    const q = draftToPayload({ ...emptyDraft(1), title: 'x', start_mode: 'fixed', start_time: '08:00', end_mode: 'prayer_relative', end_prayer: 'dhuhr', end_dir: 'before', end_offset: '10' }, 1);
    expect(q).toMatchObject({ start_time: '08:00', start_prayer: null, start_offset_min: 0, end_prayer: 'dhuhr', end_offset_min: -10, duration_min: null });
  });

  it('round-trips a stored routine', () => {
    const r = R({ id: 'a', start_mode: 'prayer_relative', start_time: null, start_prayer: 'dhuhr', start_offset_min: -10, end_mode: 'duration', end_time: null, duration_min: 45, place_id: 'p1', companion_goal_id: 'g1', color: '#2563eb' });
    const p = draftToPayload(draftFromRoutine(r), r.sort_order);
    expect(p).toMatchObject({ start_prayer: 'dhuhr', start_offset_min: -10, duration_min: 45, place_id: 'p1', companion_goal_id: 'g1', color: '#2563eb', active: true });
  });

  it('ordering helpers', () => {
    const rs = [R({ id: 'c', sort_order: 3 }), R({ id: 'a', sort_order: 1 }), R({ id: 'b', sort_order: 2 })].sort(sortRoutines);
    expect(rs.map((r) => r.id)).toEqual(['a', 'b', 'c']);
    expect(moveItem(rs, 0, 2).map((r) => r.id)).toEqual(['b', 'c', 'a']);
    expect(moveItem(rs, 0, 9)).toBe(rs);
    expect(reorderUpdates(moveItem(rs, 2, 0))).toEqual([{ id: 'c', sort_order: 1 }, { id: 'a', sort_order: 2 }, { id: 'b', sort_order: 3 }]);
    expect(reorderUpdates(rs)).toEqual([]);
    expect(nextSortOrder([...rs, R({ id: 'm', day_of_week: 1, sort_order: 9 })], 7)).toBe(4);
    expect(nextSortOrder([], 7)).toBe(1);
  });

  it('copyPayloads renumbers, retargets the day and drops identity fields', () => {
    const out = copyPayloads([R({ id: 'b', sort_order: 2 }), R({ id: 'a', sort_order: 1, title: 'A' })], 3, 5);
    expect(out.map((o) => [o.title, o.day_of_week, o.sort_order])).toEqual([['A', 3, 5], ['b', 3, 6]]);
    expect(out[0]).not.toHaveProperty('id');
    expect(out[0]).not.toHaveProperty('user_id');
  });
});

describe('event draft', () => {
  it('validates', () => {
    expect(validateEventDraft({ ...emptyEventDraft('2026-11-15'), title: '' }).title).toBeTruthy();
    expect(validateEventDraft({ ...emptyEventDraft('2026-11-15'), title: 'x', start: '10:00', end: '10:00' }).times).toBeTruthy();
    expect(validateEventDraft({ ...emptyEventDraft('2026-02-30'), title: 'x' }).date).toBeTruthy();
    expect(validateEventDraft({ ...emptyEventDraft('2026-11-15'), title: 'x', is_exception: true, routine_id: '' }).routine).toBeTruthy();
    expect(validateEventDraft({ ...emptyEventDraft('2026-11-15'), title: 'x' })).toEqual({});
  });
  it('payload converts local time to ISO and rolls to next day when end < start', () => {
    const p = eventDraftToPayload({ ...emptyEventDraft('2026-11-15'), title: 'سهرة', start: '23:00', end: '01:00' });
    expect(new Date(p.starts_at).getDate()).toBe(15);
    expect(new Date(p.ends_at).getDate()).toBe(16);
    expect(endsNextDay({ start: '23:00', end: '01:00' })).toBe(true);
    expect(endsNextDay({ start: '09:00', end: '10:00' })).toBe(false);
  });
  it('exception from a routine block keeps routine_id and is_exception', () => {
    const block: ResolvedBlock = { routineId: 'r1', eventId: null, title: 'دوام', kind: 'university', start: new Date('2026-11-15T08:00:00').toISOString(), end: new Date('2026-11-15T13:30:00').toISOString(), placeId: 'p1', companionGoalId: null };
    const d = draftFromBlock(block, 'skipped');
    expect(d).toMatchObject({ date: '2026-11-15', start: '08:00', end: '13:30', is_exception: true, routine_id: 'r1', status: 'skipped', place_id: 'p1' });
    expect(eventDraftToPayload(d)).toMatchObject({ is_exception: true, routine_id: 'r1', status: 'skipped', place_id: 'p1', notes: null });
  });
});
