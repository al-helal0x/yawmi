// OWNER: Member 2 — the glue that turns the plan, events and sleep logs into the question items (contract §3), run through pendingQuestions.
import { describe, expect, it } from 'vitest';
import blocksVec from '../../../../../contracts/test_vectors/prayer_blocks.json';
import type { CalEvent, PrayerDay, Routine, SleepLog, UserSettings } from '@/shared/types/entities';
import { hhmmOn } from '@/shared/lib/time';
import { buildDay } from '../engine/buildDay';
import { buildFieldItems, prayerOfEvent } from './fieldItems';
import { pendingQuestions } from './fieldLogic';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const TODAY = '2026-11-17', YESTERDAY = '2026-11-16';   // Tuesday, Monday
const settings = { ...base, id: 's', display_name: null, locale: 'ar', timezone: 'UTC', city: null, latitude: 0, longitude: 0, prayer_method: 3, theme: 'system',
  week_start_day: 6, bedtime_after_isha_min: 90, bedtime_prayer: null, bedtime_offset_min: 0,
  prayer_settings: {}, field_mode: true, field_state: {}, ...blocksVec.settings } as unknown as UserSettings;
const prayerDay = (date: string): PrayerDay => ({ ...base, id: 'p', date, latitude: 0, longitude: 0, method: 3, ...blocksVec.prayer_times } as PrayerDay);
const lecture = { ...base, id: 'r1', title: 'محاضرة', kind: 'university', day_of_week: 1, sort_order: 1, days_mask: 3, day_overrides: {}, start_mode: 'fixed', start_time: '08:00',
  end_mode: 'fixed', end_time: '09:00', duration_min: null, active: true, learn: true, start_prayer: null, start_offset_min: 0, end_prayer: null, end_offset_min: 0,
  place_id: null, companion_goal_id: null, color: null, from_place_id: null, to_place_id: null, margin_min: null, anchor_routine_id: null, anchor_side: null } as unknown as Routine;
const commute = { ...lecture, id: 'r2', title: 'طريق', kind: 'commute', start_time: '07:00', end_time: null, end_mode: 'duration', duration_min: 30 } as unknown as Routine;
const ev = (o: Partial<CalEvent>): CalEvent => ({ ...base, id: 'e', title: 't', kind: 'prayer', starts_at: '', ends_at: '', status: 'planned', place_id: null, routine_id: null, notes: null,
  is_exception: false, actual_start_at: null, actual_end_at: null, from_place_id: null, to_place_id: null, ...o } as CalEvent);
const local = (d: string, t: string) => hhmmOn(d, t).toISOString();

function build(events: CalEvent[] = [], sleepLogs: SleepLog[] = [], routines: Routine[] = [lecture, commute]) {
  const mk = (d: string) => ({ dateISO: d, day: buildDay(d, routines, events, prayerDay(d), settings), prayer: prayerDay(d) });
  return buildFieldItems({ todayISO: TODAY, today: mk(TODAY), yesterday: mk(YESTERDAY), events, sleepLogs });
}
const ask = (r: ReturnType<typeof build>, hhmm: string) => {
  const [h, m] = hhmm.split(':').map(Number);
  return pendingQuestions(true, [], h * 60 + m, r.items);
};

describe('items', () => {
  it('blocks: routines of today and yesterday, commutes are not items', () => {
    const r = build();
    expect(r.items.filter((i) => i.kind === 'block').map((i) => i.ref).sort()).toEqual([`r1:${YESTERDAY}`, `r1:${TODAY}`]);
  });
  it('the lecture question appears after its end and only then', () => {
    const r = build();
    const blocks = (hhmm: string) => ask(r, hhmm).now.filter((q) => q.type === 'block');
    expect(blocks('08:59')).toEqual([]);
    expect(blocks('09:10')).toEqual([{ type: 'block', ref: `r1:${TODAY}` }]);
    expect(blocks('16:10')).toEqual([]);
    expect(ask(r, '16:10').missed.map((q) => q.ref)).toEqual([`r1:${TODAY}`, `r1:${YESTERDAY}`]);
  });
  it('a done occurrence event answers the block question; a skipped one removes the block from the plan (no item left)', () => {
    const occ = (status: 'done' | 'skipped') => ev({ id: 'o', kind: 'university', routine_id: 'r1', is_exception: true, status, starts_at: local(TODAY, '08:00'), ends_at: local(TODAY, '09:00') });
    expect(build([occ('done')]).items.find((i) => i.ref === `r1:${TODAY}`)).toMatchObject({ state: 'answered' });
    expect(build([occ('skipped')]).items.find((i) => i.ref === `r1:${TODAY}`)).toBeUndefined();
    expect(pendingQuestions(true, [], 10 * 60, build([occ('done')]).items).now.filter((q) => q.type === 'block')).toEqual([]);
  });
  it('prayer: generated block is asked from its start, the question stays 2 hours after its end', () => {
    const r = build();
    expect(ask(r, '11:30').now.map((q) => q.type)).not.toContain('prayer_depart');   // the dhuhr block starts later than the adhan (iqama − prep − walk)
    expect(ask(r, '11:50').now[0]).toEqual({ type: 'prayer_depart', ref: `${TODAY}:dhuhr` });
    expect(ask(r, '14:25').now.map((q) => q.ref)).not.toContain(`${TODAY}:dhuhr`);
  });
  it('prayer: an explicit event replaces the generated block and its state follows the actual times', () => {
    const generated = build().details.get(`${TODAY}:dhuhr`);
    expect(generated).toMatchObject({ type: 'prayer' });
    const planned = { starts_at: (generated as { plannedStart: Date }).plannedStart.toISOString(), ends_at: (generated as { plannedEnd: Date }).plannedEnd.toISOString() };
    const stateOf = (o: Partial<CalEvent>) => build([ev({ ...planned, ...o })]).items.find((i) => i.ref === `${TODAY}:dhuhr`);
    expect(stateOf({})).toMatchObject({ kind: 'prayer', state: 'none' });
    expect(stateOf({ actual_start_at: local(TODAY, '11:50') })).toMatchObject({ state: 'departed' });
    expect(stateOf({ actual_start_at: local(TODAY, '11:50'), actual_end_at: local(TODAY, '12:20') })).toMatchObject({ state: 'answered' });
    expect(stateOf({ status: 'done' })).toMatchObject({ state: 'answered' });   // «prayed at home»
    expect(build([ev({ ...planned })]).items.filter((i) => i.ref === `${TODAY}:dhuhr`)).toHaveLength(1);
  });
  it('wake: asked from the planned wake and answered by a sleep log ending today', () => {
    const r = build();
    const wake = r.items.find((i) => i.kind === 'wake');
    expect(wake).toMatchObject({ ref: TODAY, state: 'open' });
    const log = { ...base, id: 'l', sleep_start: local(YESTERDAY, '23:00'), sleep_end: local(TODAY, '05:00'), source: 'manual', quality: null, notes: null } as SleepLog;
    expect(build([], [log]).items.find((i) => i.kind === 'wake')).toMatchObject({ state: 'answered' });
    expect(build([], [{ ...log, sleep_end: local(YESTERDAY, '05:00') }]).items.find((i) => i.kind === 'wake')).toMatchObject({ state: 'open' });
  });
  it('field mode off asks nothing', () => {
    expect(pendingQuestions(false, [], 600, build().items)).toEqual({ now: [], missed: [] });
  });
});

describe('prayerOfEvent', () => {
  it('maps a start time to the prayer whose adhan came last; before fajr = none', () => {
    const p = prayerDay(TODAY);
    expect(prayerOfEvent({ starts_at: local(TODAY, '13:30') }, p, TODAY)).toBe('dhuhr');
    expect(prayerOfEvent({ starts_at: local(TODAY, '11:40') }, p, TODAY)).toBe('dhuhr');
    expect(prayerOfEvent({ starts_at: local(TODAY, '04:00') }, p, TODAY)).toBeNull();
    expect(prayerOfEvent({ starts_at: local(TODAY, '13:30') }, undefined, TODAY)).toBeNull();
  });
});
