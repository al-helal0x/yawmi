// OWNER: Member 2 (half B1) — tests for the Phase 3 routine draft logic (days, "this weekday only", margin, learning, copy).
import { describe, expect, it } from 'vitest';
import {
  copyPayloads, daysWithoutPrevious, draftForWeekday, draftFromRoutine, draftToDayOverrides, draftToPayload, droppedOverrideDays, emptyDraft, nextSortOrder, validateDraft,
} from './routineDraft';
import { nextDateForWeekday } from './dates';
import { effectiveRoutine, routineAppliesOn, routineDays } from './engine/phase3';
import type { Routine } from '@/shared/types/entities';

const base = { user_id: 'u', created_at: '2026-01-01', updated_at: '', deleted_at: null };
const R = (o: Partial<Routine> & { id: string }): Routine => ({
  ...base, title: o.id, kind: 'university', day_of_week: 7, sort_order: 1, start_mode: 'fixed', start_time: '08:35', start_prayer: null, start_offset_min: 0,
  end_mode: 'fixed', end_time: '13:30', end_prayer: null, end_offset_min: 0, duration_min: null, place_id: null, companion_goal_id: null, color: null, active: true,
  days_mask: null, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null, ...o,
});

describe('days (weekday buttons)', () => {
  it('a new draft is the one chosen day; the payload carries mask + legacy day', () => {
    const p = draftToPayload({ ...emptyDraft(7), title: 'x', start_time: '08:00' }, 1);
    expect(p).toMatchObject({ day_of_week: 7, days_mask: 64, day_overrides: {} });
  });
  it('Sun + Mon → mask 65, day_of_week = lowest ISO day (Mon=1)', () => {
    const p = draftToPayload({ ...emptyDraft(7), title: 'x', start_time: '08:00', days: [7, 1] }, 1);
    expect(p).toMatchObject({ days_mask: 65, day_of_week: 1 });
  });
  it('unticking a day removes its override (contract §2)', () => {
    const r = R({ id: 'u', days_mask: 65, day_of_week: 1, day_overrides: { '1': { end_time: '14:45' }, '7': { title: 'س' } } });
    const p = draftToPayload({ ...draftFromRoutine(r), days: [7] }, 1, r);
    expect(p.day_overrides).toEqual({ '7': { title: 'س' } });
    expect(droppedOverrideDays(r, [7])).toEqual([1]);
    expect(droppedOverrideDays(r, [7, 1])).toEqual([]);
  });
  it('empty selection is rejected', () => {
    expect(validateDraft({ ...emptyDraft(7), title: 'x', start_time: '08:00', days: [] }).days).toBeTruthy();
    expect(validateDraft({ ...emptyDraft(7), title: 'x', start_time: '08:00', days: [] }, { scope: 'dayOnly' }).days).toBeUndefined();
  });
  it('legacy routine (no mask) loads as its single day and round-trips', () => {
    const r = R({ id: 'a', day_of_week: 3 });
    expect(draftFromRoutine(r).days).toEqual([3]);
    expect(routineDays(draftToPayload(draftFromRoutine(r), 1) as unknown as Routine)).toEqual([3]);
  });
  it('nextSortOrder counts multi-day routines on every day they run', () => {
    expect(nextSortOrder([R({ id: 'a', days_mask: 65, day_of_week: 1, sort_order: 4 })], 7)).toBe(5);
  });
});

describe('"this weekday only" → day_overrides', () => {
  const uni = R({ id: 'u', days_mask: 65, day_of_week: 1 });
  it('writes only keys that differ from the base (Monday ends 14:45)', () => {
    const d = { ...draftForWeekday(uni, 1), end_time: '14:45' };
    const o = draftToDayOverrides(d, uni, 1);
    expect(o).toEqual({ '1': { end_time: '14:45' } });
    expect(effectiveRoutine({ ...uni, day_overrides: o }, 1).end_time).toBe('14:45');
    expect(effectiveRoutine({ ...uni, day_overrides: o }, 7).end_time).toBe('13:30'); // Sunday untouched
  });
  it('editing back to the base value clears the override of that key', () => {
    const withO = { ...uni, day_overrides: { '1': { end_time: '14:45' } } };
    const o = draftToDayOverrides({ ...draftForWeekday(withO, 1), end_time: '13:30' }, withO, 1);
    expect(o).toEqual({});
  });
  it('keeps overrides of other weekdays and other keys', () => {
    const withO = { ...uni, day_overrides: { '1': { title: 'م' }, '7': { end_time: '12:00' } } };
    const o = draftToDayOverrides({ ...draftForWeekday(withO, 1), end_time: '14:45' }, withO, 1);
    expect(o).toEqual({ '1': { title: 'م', end_time: '14:45' }, '7': { end_time: '12:00' } });
  });
  it('unticking "active" pauses that weekday only; ticking again resumes it', () => {
    const o = draftToDayOverrides({ ...draftForWeekday(uni, 1), active: false }, uni, 1);
    expect(o).toEqual({ '1': { active: false } });
    const paused = { ...uni, day_overrides: o };
    expect(routineAppliesOn(paused, 1)).toBe(false);
    expect(routineAppliesOn(paused, 7)).toBe(true);
    expect(draftForWeekday(paused, 1).active).toBe(false);
    expect(draftToDayOverrides({ ...draftForWeekday(paused, 1), active: true }, paused, 1)).toEqual({});
  });
  it('mode change (fixed → prayer) is written as the effective mode for that day', () => {
    const d = { ...draftForWeekday(uni, 1), end_mode: 'prayer_relative' as const, end_prayer: 'dhuhr' as const, end_dir: 'before' as const, end_offset: '10' };
    const o = draftToDayOverrides(d, uni, 1)['1'];
    expect(o).toMatchObject({ end_mode: 'prayer_relative', end_prayer: 'dhuhr', end_offset_min: -10, end_time: null });
  });
});

describe('trip margin, route and learning', () => {
  const commute = { ...emptyDraft(1), title: 'طريق', kind: 'commute' as const, start_time: '07:00', duration_min: '25' };
  it('margin: blank = use settings (null); a number is stored; only for commute', () => {
    expect(draftToPayload(commute, 1).margin_min).toBeNull();
    expect(draftToPayload({ ...commute, margin: '10' }, 1).margin_min).toBe(10);
    expect(draftToPayload({ ...commute, margin: '0' }, 1).margin_min).toBe(0);
    expect(draftToPayload({ ...commute, kind: 'other', margin: '10', from_place_id: 'a', to_place_id: 'b' }, 1)).toMatchObject({ margin_min: null, from_place_id: null, to_place_id: null });
  });
  it('margin and route are validated for commute only', () => {
    expect(validateDraft({ ...commute, margin: '61' }).margin).toBeTruthy();
    expect(validateDraft({ ...commute, margin: '-1' }).margin).toBeTruthy();
    expect(validateDraft({ ...commute, margin: '' })).toEqual({});
    expect(validateDraft({ ...commute, from_place_id: 'a', to_place_id: 'a' }).route).toBeTruthy();
    expect(validateDraft({ ...commute, from_place_id: 'a', to_place_id: 'b' })).toEqual({});
    expect(validateDraft({ ...commute, kind: 'other', margin: '999' }).margin).toBeUndefined();
  });
  it('route and margin round-trip', () => {
    const r = R({ id: 'c', kind: 'commute', from_place_id: 'home', to_place_id: 'uni', margin_min: 20 });
    expect(draftToPayload(draftFromRoutine(r), 1)).toMatchObject({ from_place_id: 'home', to_place_id: 'uni', margin_min: 20 });
  });
  it('learn switch defaults on, round-trips off, and is written', () => {
    expect(emptyDraft(1).learn).toBe(true);
    expect(draftToPayload({ ...emptyDraft(1), learn: false }, 1).learn).toBe(false);
    expect(draftFromRoutine(R({ id: 'a', learn: false })).learn).toBe(false);
  });
});

describe('after_previous warning per weekday', () => {
  const a = R({ id: 'a', days_mask: 65, day_of_week: 1, sort_order: 1 });
  it('new routine: weekdays with no other active routine are flagged', () => {
    const d = { ...emptyDraft(1), days: [1, 2, 7], start_mode: 'after_previous' as const };
    expect(daysWithoutPrevious([a], d)).toEqual([2]);
  });
  it('existing routine: only earlier sort_order counts', () => {
    const b = R({ id: 'b', days_mask: 65, day_of_week: 1, sort_order: 2 });
    expect(daysWithoutPrevious([a, b], { ...draftFromRoutine(b), start_mode: 'after_previous' }, b)).toEqual([]);
    expect(daysWithoutPrevious([a, b], { ...draftFromRoutine(a), start_mode: 'after_previous' }, a)).toEqual([1, 7]);
  });
});

describe('copy', () => {
  it('copies trip/learning settings and drops mask and overrides (a copy is single-day)', () => {
    const out = copyPayloads([R({ id: 'a', kind: 'commute', margin_min: 5, from_place_id: 'h', to_place_id: 'u', learn: false, days_mask: 65 })], 3, 1)[0];
    expect(out).toMatchObject({ day_of_week: 3, margin_min: 5, from_place_id: 'h', to_place_id: 'u', learn: false });
    expect(out).not.toHaveProperty('days_mask');
    expect(out).not.toHaveProperty('day_overrides');
  });
});

describe('nextDateForWeekday', () => {
  it('today counts; otherwise the next occurrence', () => {
    expect(nextDateForWeekday('2026-12-05', 6)).toBe('2026-12-05'); // Saturday
    expect(nextDateForWeekday('2026-12-05', 7)).toBe('2026-12-06');
    expect(nextDateForWeekday('2026-12-05', 5)).toBe('2026-12-11');
    expect(nextDateForWeekday('2026-12-30', 3)).toBe('2026-12-30'); // Wed, crosses year end below
    expect(nextDateForWeekday('2026-12-30', 2)).toBe('2027-01-05');
  });
});
