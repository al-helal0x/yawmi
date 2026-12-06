// OWNER: Member 2 — tests for the «الرحلات» logic (rule T glue + rule P prefill). The scheduling maths itself is judged by routine_trips.json (engine/phase3b.test.ts).
import { describe, expect, it } from 'vitest';
import type { Routine, Trip } from '@/shared/types/entities';
import { resolveDay } from './engine/resolveRoutines';
import {
  emptyTripsDraft, legDayOverrides, legIdsOf, legPayload, legsDayDraft, legsOf, prefillTripMinutes, tripsDraftFromRows, validateLegsDay, validateTrips, withoutLegs,
} from './routineTrips';
import { defaultSettings } from '@/features/settings/useSettings';

const base = { user_id: 'u', created_at: '2026-01-01', updated_at: '', deleted_at: null };
const R = (o: Partial<Routine> & { id: string }): Routine => ({
  ...base, title: o.id, kind: 'commute', day_of_week: 7, sort_order: 1, start_mode: 'after_previous', start_time: null, start_prayer: null, start_offset_min: 0,
  end_mode: 'duration', end_time: null, end_prayer: null, end_offset_min: 0, duration_min: 30, place_id: null, companion_goal_id: null, color: null, active: true,
  days_mask: null, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: false, anchor_routine_id: null, anchor_side: null, ...o,
});
const T = (o: Partial<Trip> & { id: string }): Trip => ({
  ...base, from_place_id: 'home', to_place_id: 'uni', started_at: '2026-11-01T07:00:00Z', ended_at: null, duration_min: 30, distance_m: null, source: 'manual', notes: null, ...o,
} as Trip);
const names: Record<string, string> = { home: 'البيت', uni: 'الجامعة' };
const ctx = { anchorId: 'm', anchorTitle: 'الدوام', anchorPlaceId: 'uni', anchorDay: 7, anchorSortOrder: 2, placeName: (id: string) => names[id] };

describe('rule P — prefillTripMinutes', () => {
  it('nothing known → null; same place or missing place → null', () => {
    expect(prefillTripMinutes('home', 'uni', [], [])).toBeNull();
    expect(prefillTripMinutes('home', 'home', [R({ id: 'x', from_place_id: 'home', to_place_id: 'home' })], [])).toBeNull();
    expect(prefillTripMinutes(null, 'uni', [], [T({ id: 't' })])).toBeNull();
  });
  it('routine only → its duration; routine seeds the average while there is room (round half up)', () => {
    const r = R({ id: 'r', from_place_id: 'home', to_place_id: 'uni', duration_min: 30 });
    expect(prefillTripMinutes('home', 'uni', [r], [])).toBe(30);
    expect(prefillTripMinutes('home', 'uni', [r], [T({ id: 'a', duration_min: 35 })])).toBe(33); // (30+35)/2 = 32.5 → 33
  });
  it('8 recorded trips fill the window → the routine no longer counts; only the last 8 count', () => {
    const r = R({ id: 'r', from_place_id: 'home', to_place_id: 'uni', duration_min: 30 });
    const ts = [100, 60, 60, 60, 60, 60, 60, 60, 60].map((m, i) => T({ id: `t${i}`, duration_min: m, started_at: `2026-11-0${i + 1}T07:00:00Z` }));
    expect(prefillTripMinutes('home', 'uni', [r], ts)).toBe(60);
  });
  it('ignores the other direction, inactive/non-commute routines, deleted trips, and the routine being edited (and its legs)', () => {
    const rs = [R({ id: 'a', active: false, from_place_id: 'home', to_place_id: 'uni' }), R({ id: 'b', kind: 'course', from_place_id: 'home', to_place_id: 'uni' }),
      R({ id: 'c', from_place_id: 'uni', to_place_id: 'home' })];
    expect(prefillTripMinutes('home', 'uni', rs, [T({ id: 'x', from_place_id: 'uni', to_place_id: 'home' }), T({ id: 'y', deleted_at: '2026-11-02' })])).toBeNull();
    const own = R({ id: 'leg', from_place_id: 'home', to_place_id: 'uni', duration_min: 90, anchor_routine_id: 'm', anchor_side: 'before' });
    expect(prefillTripMinutes('home', 'uni', [own], [], ['m'])).toBeNull();
    expect(prefillTripMinutes('home', 'uni', [own], [])).toBe(90); // another routine's leg IS a known route duration
  });
  it('derives the duration of a fixed-time commute routine; trips fall back to ended_at − started_at', () => {
    const r = R({ id: 'r', from_place_id: 'home', to_place_id: 'uni', duration_min: null, start_mode: 'fixed', start_time: '07:00', end_mode: 'fixed', end_time: '07:45' });
    expect(prefillTripMinutes('home', 'uni', [r], [])).toBe(45);
    expect(prefillTripMinutes('home', 'uni', [], [T({ id: 'z', duration_min: null, started_at: '2026-11-01T07:00:00Z', ended_at: '2026-11-01T07:20:00Z' })])).toBe(20);
  });
});

describe('legs ⇄ rows', () => {
  const main = R({ id: 'm', kind: 'university', title: 'الدوام', place_id: 'uni', sort_order: 2, start_mode: 'fixed', start_time: '08:35', end_mode: 'fixed', end_time: '13:30', days_mask: 65, day_of_week: 1 });
  const before = R({ id: 'l1', anchor_routine_id: 'm', anchor_side: 'before', from_place_id: 'home', to_place_id: 'uni', duration_min: 120, margin_min: 10 });
  const after = R({ id: 'l2', anchor_routine_id: 'm', anchor_side: 'after', from_place_id: 'uni', to_place_id: 'home', duration_min: 120 });
  const gone = R({ id: 'l3', anchor_routine_id: 'm', anchor_side: 'after', deleted_at: '2026-11-02' });
  const all = [main, before, after, gone, R({ id: 'other', anchor_routine_id: 'zzz', anchor_side: 'before' })];

  it('withoutLegs hides legs; legsOf picks live legs by side; legIdsOf lists them for the cascade delete', () => {
    expect(withoutLegs(all).map((r) => r.id)).toEqual(['m']);
    expect(legsOf(all, 'm').before?.id).toBe('l1');
    expect(legsOf(all, 'm').after?.id).toBe('l2');
    expect(legIdsOf(all, 'm').sort()).toEqual(['l1', 'l2']);
    expect(legIdsOf(all, 'nobody')).toEqual([]);
  });
  it('draft from rows: the other end is `from` for the before-leg and `to` for the after-leg', () => {
    const d = tripsDraftFromRows(all, 'm');
    expect(d.before).toMatchObject({ enabled: true, place_id: 'home', duration: '120', margin: '10', durationTouched: true });
    expect(d.after).toMatchObject({ enabled: true, place_id: 'home', duration: '120', margin: '' });
    expect(tripsDraftFromRows(all, undefined)).toEqual(emptyTripsDraft());
  });
  it('payload per rule T: commute, after_previous + duration, own route, anchor link, no own weekday set, no learning', () => {
    const d = tripsDraftFromRows(all, 'm');
    const p = legPayload('before', d.before, ctx);
    expect(p).toMatchObject({
      title: 'رحلة: البيت ← الجامعة', kind: 'commute', start_mode: 'after_previous', start_time: null, end_mode: 'duration', duration_min: 120, days_mask: null,
      learn: false, margin_min: 10, from_place_id: 'home', to_place_id: 'uni', anchor_routine_id: 'm', anchor_side: 'before', day_of_week: 7, sort_order: 2,
    });
    expect(legPayload('after', d.after, ctx)).toMatchObject({ title: 'رحلة: الجامعة ← البيت', from_place_id: 'uni', to_place_id: 'home', anchor_side: 'after', margin_min: null });
  });
  it('keeps the stored day_overrides and colour of an existing leg when it is saved again', () => {
    const p = legPayload('after', tripsDraftFromRows(all, 'm').after, { ...ctx, current: { day_overrides: { '7': { duration_min: 150 } }, color: '#111' } });
    expect(p.day_overrides).toEqual({ '7': { duration_min: 150 } });
    expect(p.color).toBe('#111');
  });
  it('the saved legs drive the engine: university + both legs, exactly like the routine_trips vector', () => {
    const d = tripsDraftFromRows(all, 'm');
    const rows = [main, R({ id: 'a', ...legPayload('before', d.before, ctx) } as any), R({ id: 'b', ...legPayload('after', d.after, ctx) } as any)]
      .map((r) => ({ ...r, id: r.id === 'm' ? 'm' : r.id }));
    rows[1].anchor_routine_id = 'm'; rows[2].anchor_routine_id = 'm';
    const prayer = { ...base, id: 'p', date: '2026-11-15', latitude: 0, longitude: 0, method: 3, fajr: '05:10' } as any;
    const out = resolveDay('2026-11-15', rows, [], prayer, defaultSettings());
    const hm = (iso: string) => new Date(iso).toTimeString().slice(0, 5);
    expect(out.map((b) => [b.title, hm(b.start), hm(b.end)])).toEqual([
      ['رحلة: البيت ← الجامعة', '06:35', '08:35'], ['الدوام', '08:35', '13:30'], ['رحلة: الجامعة ← البيت', '13:30', '15:30'],
    ]);
  });
});

describe('validateTrips', () => {
  const on = (o: object = {}) => ({ enabled: true, place_id: 'home', duration: '60', durationTouched: true, margin: '', ...o });
  it('a disabled leg is never validated', () => expect(validateTrips({ before: { ...on(), enabled: false, duration: 'x' }, after: { ...on(), enabled: false } }, '')).toEqual({}));
  it('needs the routine place, a different other place, a duration 1..1440 and a margin 0..60', () => {
    expect(validateTrips({ before: on(), after: on() }, '')).toMatchObject({ before_place: 'no_routine_place', after_place: 'no_routine_place' });
    expect(validateTrips({ before: on({ place_id: '' }), after: on({ place_id: 'uni' }) }, 'uni')).toMatchObject({ before_place: 'no_place', after_place: 'same_place' });
    expect(validateTrips({ before: on({ duration: '0' }), after: on({ duration: '1441', margin: '61' }) }, 'uni')).toMatchObject({ before_duration: 'bad_duration', after_duration: 'bad_duration', after_margin: 'bad_margin' });
    expect(validateTrips({ before: on(), after: on({ margin: '0' }) }, 'uni')).toEqual({});
  });
});

describe('«هذا اليوم فقط» for the legs (only active + duration_min)', () => {
  const leg = R({ id: 'l', anchor_routine_id: 'm', anchor_side: 'after', duration_min: 120, day_overrides: { '7': { duration_min: 150 }, '1': { active: false } } });
  it('initial values come from the stored override of that weekday', () => {
    const d = legsDayDraft([R({ id: 'm' }), leg], 'm', 7);
    expect(d.after).toEqual({ noTripToday: false, duration: '150' });
    expect(legsDayDraft([R({ id: 'm' }), leg], 'm', 1).after).toEqual({ noTripToday: true, duration: '' });
    expect(d.before).toEqual({ noTripToday: false, duration: '' });
  });
  it('«لا رحلة عودة اليوم» writes active:false; «مدة مختلفة» writes duration_min; equal to base / empty clears it; other weekdays untouched', () => {
    expect(legDayOverrides(leg, 2, { noTripToday: true, duration: '' })).toMatchObject({ '2': { active: false }, '7': { duration_min: 150 }, '1': { active: false } });
    expect(legDayOverrides(leg, 7, { noTripToday: false, duration: '200' })['7']).toEqual({ duration_min: 200 });
    expect(legDayOverrides(leg, 7, { noTripToday: false, duration: '120' })['7']).toBeUndefined(); // = base → override removed
    expect(legDayOverrides(leg, 7, { noTripToday: false, duration: '' })['7']).toBeUndefined();
  });
  it('a weekday override really changes the engine: no return on Sunday / 150 minutes on Sunday', () => {
    const main = R({ id: 'm', kind: 'university', start_mode: 'fixed', start_time: '08:35', end_mode: 'fixed', end_time: '13:30', days_mask: 65, day_of_week: 1 });
    const prayer = { ...base, id: 'p', date: '2026-11-15', latitude: 0, longitude: 0, method: 3, fajr: '05:10' } as any;
    const run = (l: Routine) => resolveDay('2026-11-15', [main, l], [], prayer, defaultSettings()).map((b) => b.routineId);
    const off = { ...leg, day_overrides: legDayOverrides(leg, 7, { noTripToday: true, duration: '' }) };
    expect(run(off)).toEqual(['m']);
    const longer = { ...leg, day_overrides: legDayOverrides({ ...leg, day_overrides: {} }, 7, { noTripToday: false, duration: '200' }) };
    const blocks = resolveDay('2026-11-15', [main, longer], [], prayer, defaultSettings());
    expect(Math.round((new Date(blocks[1].end).getTime() - new Date(blocks[1].start).getTime()) / 60000)).toBe(200);
  });
  it('validateLegsDay rejects a non-numeric / zero duration', () => {
    expect(validateLegsDay({ before: { noTripToday: false, duration: '' }, after: { noTripToday: false, duration: '0' } })).toEqual({ after_duration: 'bad_duration' });
    expect(validateLegsDay({ before: { noTripToday: false, duration: '45' }, after: { noTripToday: true, duration: '' } })).toEqual({});
  });
});
