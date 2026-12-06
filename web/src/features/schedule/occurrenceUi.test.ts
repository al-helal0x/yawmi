// OWNER: Member 2 (half B2) — execution recording glue (§4) + one-off trip fields. The maths itself is tested in engine/phase3.test.ts.
import { describe, expect, it } from 'vitest';
import type { CalEvent, Routine } from '@/shared/types/entities';
import { defaultSettings } from '@/features/settings/useSettings';
import { availableActions, defaultTimes, runOccurrence, type OccurrenceInput } from './occurrenceUi';
import { draftFromEvent, emptyEventDraft, eventDraftToPayload, validateEventDraft } from './eventDraft';
import { hhmmOn } from '@/shared/lib/time';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const hm = (iso: string | null) => { if (!iso) return null; const d = new Date(iso); return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; };
const uni = (o: Partial<Routine> = {}): Routine => ({
  ...base, id: 'uni', title: 'الجامعة', kind: 'university', day_of_week: 1, sort_order: 1, start_mode: 'fixed', start_time: '08:35', start_prayer: null, start_offset_min: 0,
  end_mode: 'fixed', end_time: '13:30', end_prayer: null, end_offset_min: 0, duration_min: null, place_id: 'p1', companion_goal_id: null, color: null, active: true,
  days_mask: 65, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null, ...o,
});
const ev = (o: Partial<CalEvent>): CalEvent => ({
  ...base, id: 'e1', title: 'الجامعة', kind: 'university', starts_at: '', ends_at: '', status: 'planned', place_id: null, routine_id: 'uni', notes: null, is_exception: true,
  actual_start_at: null, actual_end_at: null, from_place_id: null, to_place_id: null, ...o,
});
const SUN = '2026-11-15';
const input = (o: Partial<OccurrenceInput> = {}): OccurrenceInput => ({ routine: uni(), dateISO: SUN, routines: [uni()], events: [], prayer: undefined, settings: defaultSettings(), ...o });

describe('runOccurrence (§4 glue)', () => {
  it('«انتهيت الآن»: done exception, baseline plan kept, actual end = now', () => {
    const now = hhmmOn(SUN, '13:10');
    const r = runOccurrence(input(), { type: 'finishNow', now });
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    expect(r.event).toMatchObject({ status: 'done', is_exception: true, routine_id: 'uni', kind: 'university', title: 'الجامعة' });
    expect([hm(r.event.starts_at), hm(r.event.ends_at)]).toEqual(['08:35', '13:30']);
    expect(hm(r.event.actual_end_at)).toBe('13:10');
    expect(r.event.actual_start_at).toBeNull();
    expect(r.event).not.toHaveProperty('id');
  });
  it('edited times: blank start is not recorded; an end before the start rolls to the next day', () => {
    const a = runOccurrence(input(), { type: 'editTimes', start: '', end: '13:00' });
    expect(a.ok && a.event.actual_start_at).toBeNull();
    expect(a.ok && hm(a.event.actual_end_at)).toBe('13:00');
    const b = runOccurrence(input(), { type: 'editTimes', start: '23:00', end: '01:00' });
    expect(b.ok && new Date(b.event.actual_end_at!).getDate()).toBe(16);
  });
  it('updates the existing occurrence of that date instead of duplicating it', () => {
    const existing = ev({ starts_at: hhmmOn(SUN, '08:35').toISOString(), ends_at: hhmmOn(SUN, '13:30').toISOString(), status: 'planned' });
    const r = runOccurrence(input({ events: [existing] }), { type: 'editTimes', start: '08:40', end: '13:00' });
    expect(r.ok && r.event.id).toBe('e1');
    const s = runOccurrence(input({ events: [existing] }), { type: 'skip' });
    expect(s.ok && s.event.id).toBe('e1');
  });
  it('«إلغاء هذا اليوم»: skipped on the baseline times, routine untouched', () => {
    const r = runOccurrence(input(), { type: 'skip' });
    expect(r.ok && r.event).toMatchObject({ status: 'skipped', is_exception: true, routine_id: 'uni', actual_start_at: null, actual_end_at: null });
    expect(r.ok && [hm(r.event.starts_at), hm(r.event.ends_at)]).toEqual(['08:35', '13:30']);
  });
  it('«تعديل هذا اليوم فقط»: planned exception with the other times', () => {
    const r = runOccurrence(input(), { type: 'dayOnly', start: '09:00', end: '12:00' });
    expect(r.ok && r.event).toMatchObject({ status: 'planned', is_exception: true, routine_id: 'uni', actual_end_at: null });
    expect(r.ok && [hm(r.event.starts_at), hm(r.event.ends_at)]).toEqual(['09:00', '12:00']);
  });
  it('errors come from the engine: not scheduled that weekday, bad times', () => {
    expect(runOccurrence(input({ dateISO: '2026-11-17' }), { type: 'skip' })).toEqual({ ok: false, error: 'not_scheduled' });   // Tuesday
    expect(runOccurrence(input({ dateISO: '2026-11-17' }), { type: 'finishNow', now: hhmmOn('2026-11-17', '10:00') })).toEqual({ ok: false, error: 'not_scheduled' });
    expect(runOccurrence(input(), { type: 'dayOnly', start: 'xx', end: '12:00' })).toEqual({ ok: false, error: 'bad_times' });
    expect(runOccurrence(input(), { type: 'dayOnly', start: '10:00', end: '10:00' })).toEqual({ ok: false, error: 'bad_times' });
    expect(runOccurrence(input(), { type: 'editTimes', start: '', end: 'zz' })).toEqual({ ok: false, error: 'bad_times' });
  });
  it('a weekday paused by day_overrides cannot be recorded', () => {
    const paused = uni({ day_overrides: { '7': { active: false } } });
    expect(runOccurrence(input({ routine: paused, routines: [paused] }), { type: 'finishNow', now: hhmmOn(SUN, '13:00') })).toEqual({ ok: false, error: 'not_scheduled' });
  });
});

describe('availableActions', () => {
  it('today: everything; past: real times only for done / all but finish-now otherwise; future: plan changes only', () => {
    expect(availableActions('2026-11-15', '2026-11-15', undefined)).toEqual({ finishNow: true, editTimes: true, skip: true, dayOnly: true });
    expect(availableActions('2026-11-14', '2026-11-15', 'planned')).toEqual({ finishNow: false, editTimes: true, skip: true, dayOnly: true });
    expect(availableActions('2026-11-16', '2026-11-15', undefined)).toEqual({ finishNow: false, editTimes: false, skip: true, dayOnly: true });
  });
  it('a done occurrence can only have its times edited', () => {
    expect(availableActions('2026-11-15', '2026-11-15', 'done')).toEqual({ finishNow: false, editTimes: true, skip: false, dayOnly: false });
  });
});

describe('defaultTimes', () => {
  const b = { start: hhmmOn(SUN, '08:35').toISOString(), end: hhmmOn(SUN, '13:27').toISOString(), plannedEnd: hhmmOn(SUN, '13:30').toISOString() };
  it('prefills the baseline plan, not the learned average', () => expect(defaultTimes(b)).toEqual({ start: '08:35', end: '13:30' }));
  it('prefills the recorded actual times when there are some', () => expect(defaultTimes({ ...b, isActual: true })).toEqual({ start: '08:35', end: '13:27' }));
  it('no learned shift: the block end', () => expect(defaultTimes({ start: b.start, end: b.end })).toEqual({ start: '08:35', end: '13:27' }));
});

describe('one-off trip fields on EventForm (§3)', () => {
  const d = { ...emptyEventDraft(SUN), title: 'رحلة', kind: 'commute' as const };
  it('stores from/to for commute events only', () => {
    expect(eventDraftToPayload({ ...d, from_place_id: 'a', to_place_id: 'b' })).toMatchObject({ from_place_id: 'a', to_place_id: 'b' });
    expect(eventDraftToPayload({ ...d, from_place_id: '', to_place_id: '' })).toMatchObject({ from_place_id: null, to_place_id: null });
    expect(eventDraftToPayload({ ...d, kind: 'other', from_place_id: 'a', to_place_id: 'b' })).toMatchObject({ from_place_id: null, to_place_id: null });
  });
  it('same place twice is rejected; one side only is fine', () => {
    expect(validateEventDraft({ ...d, from_place_id: 'a', to_place_id: 'a' }).route).toBeTruthy();
    expect(validateEventDraft({ ...d, from_place_id: 'a', to_place_id: '' })).toEqual({});
    expect(validateEventDraft({ ...d, kind: 'other', from_place_id: 'a', to_place_id: 'a' }).route).toBeUndefined();
  });
  it('round-trips an existing event', () => {
    const e = ev({ kind: 'commute', routine_id: null, is_exception: false, from_place_id: 'a', to_place_id: 'b', starts_at: hhmmOn(SUN, '07:00').toISOString(), ends_at: hhmmOn(SUN, '07:30').toISOString() });
    expect(draftFromEvent(e)).toMatchObject({ from_place_id: 'a', to_place_id: 'b' });
  });
  it('editing an event never touches its actual times (the payload does not carry them)', () => {
    expect(eventDraftToPayload({ ...d })).not.toHaveProperty('actual_end_at');
  });
});
