// OWNER: Member 2 (half A) — Phase 3 engine tests. Judges: contracts/test_vectors/{routine_multiday,monday_full_day,routine_learning}.json.
import { describe, expect, it } from 'vitest';
import multiday from '../../../../../contracts/test_vectors/routine_multiday.json';
import monday from '../../../../../contracts/test_vectors/monday_full_day.json';
import learning from '../../../../../contracts/test_vectors/routine_learning.json';
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import { resolveDay } from './resolveRoutines';
import { buildDay } from './buildDay';
import { dayBounds } from './computeGaps';
import {
  buildDayOnlyEvent, buildEditedTimesEvent, buildFinishNowEvent, buildLedger, buildOccurrenceEvent, buildSkipEvent,
  clearDayOverride, effectiveMarginMin, findOccurrence, marginSpans, planVsAverage, routineAppliesOn, routineDays, setRoutineDays, writeDayOverride,
} from './phase3';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const hm = (iso: string) => { const d = new Date(iso); return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; };
const settings = (o: Partial<UserSettings> = {}): UserSettings => ({
  ...base, id: 's', display_name: null, locale: 'ar', timezone: 'UTC', city: null, latitude: 0, longitude: 0, prayer_method: 3, theme: 'system',
  week_start_day: 6, bedtime_after_isha_min: 90, safety_margin_pct: 10, bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: null,
  wake_offset_min: 0, trip_margin_min: 15, prayer_settings: null, field_mode: false, field_state: {}, ...o,
});
const routine = (o: Record<string, unknown>): Routine => ({
  ...base, kind: 'other', day_of_week: 1, sort_order: 0, start_mode: 'fixed', start_time: null, start_prayer: null, start_offset_min: 0,
  end_mode: 'fixed', end_time: null, end_prayer: null, end_offset_min: 0, duration_min: null, place_id: null, companion_goal_id: null, color: null,
  active: true, days_mask: null, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null, ...o,
} as Routine);
const event = (o: Record<string, unknown>): CalEvent => ({
  ...base, kind: 'other', status: 'planned', place_id: null, routine_id: null, notes: null, is_exception: false,
  actual_start_at: null, actual_end_at: null, from_place_id: null, to_place_id: null, ...o,
} as CalEvent);
const prayerDay = (date: string, p: Record<string, string>): PrayerDay => ({ ...base, id: 'p' + date, date, latitude: 0, longitude: 0, method: 3, ...p } as PrayerDay);
const blocksOf = (bl: { title: string; start: string; end: string }[]) =>
  bl.map((b) => [b.title, hm(b.start), hm(b.end)]).sort((a, b) => (a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : a[2] < b[2] ? -1 : 1));

describe('routine_multiday.json (rule R)', () => {
  const v = multiday as any;
  const routines: Routine[] = v.routines.map(routine);
  const events: CalEvent[] = v.events.map(event);
  for (const c of v.cases) {
    it(`${c.date} (ISO ${c.iso_dow})`, () => {
      const out = resolveDay(c.date, routines, events, prayerDay(c.date, v.prayer_times[c.date]), settings());
      expect(blocksOf(out)).toEqual(c.expected_blocks);
    });
  }
});

describe('monday_full_day.json (rules M + A)', () => {
  const v = monday as any;
  const routines: Routine[] = v.routines.map(routine);
  const st = settings(v.settings);
  const day = buildDay(v.date, routines, [], prayerDay(v.date, v.prayer_times[v.date]), st);
  it('blocks', () => expect(blocksOf(day.blocks)).toEqual(v.expected_blocks));
  it('window = wake (fajr+0) .. target_bedtime', () => expect([hm(day.dayStart.toISOString()), hm(day.dayEnd.toISOString())]).toEqual(v.window));
  it('gaps exclude trip margins', () =>
    expect(day.gaps.map((g) => ({ start: hm(g.start), end: hm(g.end), minutes: g.minutes, usable_min: g.usableMinutes }))).toEqual(v.expected_gaps));
  it('ledger matches and balances', () => {
    const { accounts, freeMin, crumbsMin, windowMin, balanced } = day.ledger;
    expect({ accounts, free_min: freeMin, crumbs_min: crumbsMin, window_min: windowMin, balanced }).toEqual(v.expected_ledger);
    expect(Object.values(accounts).reduce((a, b) => a + b, 0) + freeMin + crumbsMin).toBe(windowMin);
  });
  it('margins are clipped by blocks and never stored', () => {
    const total = day.ledger.margins.reduce((s, m) => s + m.minutes, 0);
    expect(total).toBe(v.expected_ledger.accounts.margin);
  });
});

describe('routine_learning.json (rule L)', () => {
  const v = learning as any;
  const r = routine(v.from_events.routine);
  for (const c of v.from_events.cases) {
    it(c.name, () => {
      const ev = c.events.map(event);
      const out = resolveDay(c.date, [r], ev, prayerDay(c.date, v.from_events.prayer_times[c.date]), settings());
      expect(out.length ? hm(out[0].end) : null).toBe(c.expected_end);
    });
  }
});

describe('rule R details', () => {
  it('legacy row (no mask) runs on day_of_week only; mask null and 0 are the same', () => {
    const r = routine({ id: 'a', day_of_week: 3 });
    expect([1, 2, 3, 4].map((d) => routineAppliesOn(r, d))).toEqual([false, false, true, false]);
    expect(routineAppliesOn({ ...r, days_mask: 0 }, 3)).toBe(true);
    expect(routineDays({ days_mask: 0, day_of_week: 3 })).toEqual([3]);
  });
  it('override active:false switches one weekday off; inactive routine never runs', () => {
    const r = routine({ id: 'a', days_mask: 127, day_overrides: { '5': { active: false } } });
    expect(routineAppliesOn(r, 5)).toBe(false);
    expect(routineAppliesOn(r, 4)).toBe(true);
    expect(routineAppliesOn({ ...r, active: false }, 4)).toBe(false);
  });
  it('override fields merge; unknown keys (id) are ignored; title override shows on the block', () => {
    const r = routine({ id: 'a', title: 'x', days_mask: 3, start_time: '08:00', end_time: '09:00', day_overrides: { '2': { title: 'y', end_time: '10:00', id: 'evil' } } });
    const [mon] = resolveDay('2026-11-16', [r], [], undefined as any, settings());
    const [tue] = resolveDay('2026-11-17', [r], [], undefined as any, settings());
    expect([mon.title, mon.routineId, hm(mon.end)]).toEqual(['x', 'a', '09:00']);
    expect([tue.title, tue.routineId, hm(tue.end)]).toEqual(['y', 'a', '10:00']);
  });
  it('tolerates a malformed day_overrides', () => {
    for (const bad of [null, 'oops', [], 5]) {
      const r = routine({ id: 'a', days_mask: 1, start_time: '08:00', end_time: '09:00', day_overrides: bad });
      expect(resolveDay('2026-11-16', [r], [], undefined as any, settings())).toHaveLength(1);
    }
  });
  it('setRoutineDays: mask, lowest day_of_week, drops overrides of unticked days, rejects empty', () => {
    const r = routine({ id: 'a', day_overrides: { '1': { end_time: '14:00' }, '3': { start_time: '17:30' } } });
    expect(setRoutineDays(r, [7, 3])).toEqual({ days_mask: 68, day_of_week: 3, day_overrides: { '3': { start_time: '17:30' } } });
    expect(setRoutineDays(r, [])).toBeNull();
  });
  it('writeDayOverride / clearDayOverride', () => {
    const a = writeDayOverride({}, 1, { end_time: '14:45', bogus: 1 } as any);
    expect(a).toEqual({ '1': { end_time: '14:45' } });
    expect(writeDayOverride(a, 1, { end_time: undefined })).toEqual({});
    expect(clearDayOverride(a, 1)).toEqual({});
  });
});

describe('rule M details', () => {
  const day = (rs: Routine[], st = settings()) => buildDay('2026-11-16', rs, [], prayerDay('2026-11-16', { fajr: '05:00', isha: '18:00' }), st);
  const trip = (o: Record<string, unknown>) => routine({ id: 't', kind: 'commute', days_mask: 1, start_time: '10:00', end_mode: 'duration', duration_min: 60, ...o });
  it('routine margin_min overrides the settings margin; 0 means none', () => {
    expect(effectiveMarginMin({ marginMin: 5 }, settings())).toBe(5);
    expect(effectiveMarginMin({ marginMin: null }, settings({ trip_margin_min: 20 }))).toBe(20);
    expect(marginSpans([{ kind: 'commute', start: '2026-11-16T10:00:00', end: '2026-11-16T11:00:00', marginMin: 0 }], settings())).toEqual([]);
  });
  it('only commute blocks get margins; events of kind commute too', () => {
    expect(day([routine({ id: 'u', kind: 'university', days_mask: 1, start_time: '10:00', end_time: '11:00' })]).ledger.accounts.margin).toBeUndefined();
    expect(day([trip({})]).ledger.accounts.margin).toBe(30);
    const ev = event({ id: 'e', kind: 'commute', starts_at: '2026-11-16T10:00:00', ends_at: '2026-11-16T11:00:00' });
    const out = buildDay('2026-11-16', [], [ev], prayerDay('2026-11-16', { fajr: '05:00', isha: '18:00' }), settings());
    expect(out.ledger.accounts.margin).toBe(30);
  });
  it('blocks win over margins; the day window clips them', () => {
    const lec = routine({ id: 'u', kind: 'university', days_mask: 1, start_time: '11:00', end_time: '12:00' });
    expect(day([trip({}), lec]).ledger.accounts.margin).toBe(15); // after-margin 11:00-11:15 is taken by the lecture
    const early = trip({ start_time: '05:05' });
    expect(day([early]).ledger.accounts.margin).toBe(5 + 15); // before-margin clipped at the 05:00 window start
  });
  it('an event of a routine uses that routine margin_min', () => {
    const r = trip({ margin_min: 5 });
    const ev = event({ id: 'e', routine_id: 't', is_exception: true, status: 'done', kind: 'commute', starts_at: '2026-11-16T10:00:00', ends_at: '2026-11-16T11:00:00', actual_end_at: '2026-11-16T11:10:00' });
    expect(buildDay('2026-11-16', [r], [ev], prayerDay('2026-11-16', { fajr: '05:00', isha: '18:00' }), settings()).ledger.accounts.margin).toBe(10);
  });
  it('ledger invariant holds with overlaps (earliest start wins)', () => {
    const a = routine({ id: 'a', kind: 'course', days_mask: 1, start_time: '09:00', end_time: '12:00' });
    const b = routine({ id: 'b', kind: 'university', days_mask: 1, start_time: '10:00', end_time: '13:00', sort_order: 1 });
    const l = day([a, b, trip({ start_time: '12:30' })]).ledger;
    expect(l.accounts).toMatchObject({ course: 180, university: 60 });
    expect(l.balanced).toBe(true);
  });
});

describe('rule L details', () => {
  const home = routine({ id: 'h', kind: 'commute', days_mask: 3, start_time: '19:30', end_time: '20:10' }); // Mon + Tue
  const occ = (date: string, act: string, o: Record<string, unknown> = {}) => event({
    id: 'o' + date + act, routine_id: 'h', is_exception: true, status: 'done', kind: 'commute',
    starts_at: `${date}T19:30:00`, ends_at: `${date}T20:10:00`, actual_end_at: `${date}T${act}:00`, ...o,
  });
  const endOn = (date: string, r: Routine, evs: CalEvent[]) => { const b = resolveDay(date, [r], evs, undefined as any, settings())[0]; return b ? hm(b.end) : null; };
  it('learn=false ignores the history; the plan is never rewritten', () => {
    expect(endOn('2026-11-16', { ...home, learn: false }, [occ('2026-11-02', '20:00')])).toBe('20:10');
    expect(home.end_time).toBe('20:10');
  });
  it('Monday and Tuesday learn separately', () => {
    const evs = [occ('2026-11-02', '20:00')]; // a Monday
    expect(endOn('2026-11-16', home, evs)).toBe('20:05');
    expect(endOn('2026-11-17', home, evs)).toBe('20:10');
  });
  it('deleted occurrences and non-done ones do not count; |deviation| > 90 is ignored', () => {
    expect(endOn('2026-11-16', home, [occ('2026-11-02', '20:00', { deleted_at: '2026-11-03T00:00:00Z' })])).toBe('20:10');
    expect(endOn('2026-11-16', home, [occ('2026-11-02', '20:00', { status: 'planned' })])).toBe('20:10');
    expect(endOn('2026-11-16', home, [occ('2026-11-02', '22:00')])).toBe('20:10');
  });
  it('the learned end must stay at least 5 minutes after the start', () => {
    const tiny = routine({ id: 'h', days_mask: 1, start_time: '19:30', end_time: '19:36' });
    expect(endOn('2026-11-16', tiny, [occ('2026-11-02', '19:26'), occ('2026-11-09', '19:26')])).toBe('19:36'); // 19:36-4 would be 19:32 < start+5
  });
  it('block exposes plannedEnd and learnedShiftMin; planVsAverage gives "planned 20:10, average 20:07"', () => {
    const evs = [occ('2026-11-02', '20:00'), occ('2026-11-09', '20:10')];
    const [b] = resolveDay('2026-11-16', [home], evs, undefined as any, settings());
    expect([hm(b.end), hm(b.plannedEnd!), b.learnedShiftMin]).toEqual(['20:07', '20:10', -3]);
    const p = planVsAverage(home, '2026-11-16', [home], evs, undefined, settings())!;
    expect([hm(p.plannedEnd), hm(p.averageEnd), p.shiftMin, p.applied, p.observations]).toEqual(['20:10', '20:07', -3, true, 2]);
    expect(planVsAverage({ ...home, learn: false }, '2026-11-16', [home], evs, undefined, settings())!.applied).toBe(false);
    expect(planVsAverage(home, '2026-11-18', [home], evs, undefined, settings())).toBeNull(); // Wednesday
  });
  it('an occurrence event replaces the routine block with actual times on that date', () => {
    const ev = occ('2026-11-16', '20:25');
    const [b] = resolveDay('2026-11-16', [home], [ev], undefined as any, settings());
    expect([b.eventId, hm(b.start), hm(b.end), b.isActual]).toEqual([ev.id, '19:30', '20:25', true]);
  });
});

describe('§4 occurrence events and exceptions', () => {
  // university Sun+Mon 08:35-13:30, Monday ends 14:45 (override); learned shift must NOT leak into the stored plan
  const uni = routine({ id: 'u', title: 'الدوام', kind: 'university', place_id: 'pl', from_place_id: 'a', to_place_id: 'b', days_mask: 65, start_time: '08:35', end_time: '13:30', day_overrides: { '1': { end_time: '14:45' } } });
  const ctx = { routine: uni, routines: [uni], prayer: undefined, settings: settings(), dateISO: '2026-11-16' };
  const prior = event({ id: 'p', routine_id: 'u', is_exception: true, status: 'done', starts_at: '2026-11-09T08:35:00', ends_at: '2026-11-09T14:45:00', actual_end_at: '2026-11-09T14:25:00' });
  it('"finished now": baseline plan in starts_at/ends_at, actual end = now, status done, exception, copied fields', () => {
    const now = new Date('2026-11-16T14:10:00');
    const r = buildFinishNowEvent({ ...ctx, now });
    if (!r.ok) throw new Error(r.error);
    expect(r.event).toMatchObject({
      routine_id: 'u', is_exception: true, status: 'done', title: 'الدوام', kind: 'university', place_id: 'pl', from_place_id: 'a', to_place_id: 'b',
      actual_start_at: null, anchor_prayer: null,
    });
    expect([hm(r.event.starts_at), hm(r.event.ends_at), hm(r.event.actual_end_at!)]).toEqual(['08:35', '14:45', '14:10']);
  });
  it('baseline is used even when a learned shift is active (events passed elsewhere do not matter)', () => {
    expect(hm(planVsAverage(uni, '2026-11-16', [uni], [prior], undefined, settings())!.plannedEnd)).toBe('14:45');
    const r = buildFinishNowEvent({ ...ctx, now: new Date('2026-11-16T14:30:00') });
    expect(r.ok && hm(r.event.ends_at)).toBe('14:45');
  });
  it('edited times (HH:MM), reuse of the existing occurrence id, midnight roll-over', () => {
    const existing = event({ id: 'ex', routine_id: 'u', is_exception: true, starts_at: '2026-11-16T08:35:00', ends_at: '2026-11-16T14:45:00', notes: 'n' });
    const r = buildEditedTimesEvent({ ...ctx, start: '08:40', end: '14:00', existing });
    expect(r.ok && [r.event.id, r.event.notes, hm(r.event.actual_start_at!), hm(r.event.actual_end_at!)]).toEqual(['ex', 'n', '08:40', '14:00']);
    const late = buildEditedTimesEvent({ ...ctx, end: '00:20' });
    expect(late.ok && new Date(late.event.actual_end_at!).getDate()).toBe(17);
  });
  it('errors: not scheduled that day, end not after start, bad input', () => {
    expect(buildFinishNowEvent({ ...ctx, dateISO: '2026-11-17', now: new Date('2026-11-17T10:00:00') })).toEqual({ ok: false, error: 'not_scheduled' });
    expect(buildFinishNowEvent({ ...ctx, now: new Date('2026-11-16T07:00:00') })).toEqual({ ok: false, error: 'bad_times' });
    expect(buildEditedTimesEvent({ ...ctx, end: '25:00' })).toEqual({ ok: false, error: 'bad_times' });
    expect(buildOccurrenceEvent({ ...ctx, actual: { end: 'nope' } })).toEqual({ ok: false, error: 'bad_times' });
  });
  it('skip and this-day-only exceptions replace / cancel only that date', () => {
    const skip = buildSkipEvent(ctx);
    const only = buildDayOnlyEvent({ ...ctx, start: '09:00', end: '12:00' });
    if (!skip.ok || !only.ok) throw new Error('unexpected');
    expect([skip.event.status, skip.event.is_exception, skip.event.routine_id]).toEqual(['skipped', true, 'u']);
    expect([only.event.status, hm(only.event.starts_at), hm(only.event.ends_at)]).toEqual(['planned', '09:00', '12:00']);
    const skipped = event({ id: 's', ...skip.event });
    expect(resolveDay('2026-11-16', [uni], [skipped], undefined as any, settings())).toEqual([]);
    expect(resolveDay('2026-11-15', [uni], [skipped], undefined as any, settings())).toHaveLength(1); // Sunday untouched
    const moved = resolveDay('2026-11-16', [uni], [event({ id: 'm', ...only.event })], undefined as any, settings());
    expect(moved.map((b) => [b.eventId, hm(b.start), hm(b.end)])).toEqual([['m', '09:00', '12:00']]);
    expect(findOccurrence([skipped], 'u', '2026-11-16')?.id).toBe('s');
    expect(findOccurrence([skipped], 'u', '2026-11-15')).toBeUndefined();
  });
});

describe('rule S window (dayBounds)', () => {
  const pr = prayerDay('2026-11-16', { fajr: '05:11', isha: '18:19', dhuhr: '11:40' });
  const s = { bedtime_after_isha_min: 90 };
  it('fixed (no anchors): unchanged', () => {
    const b = dayBounds('2026-11-16', pr, s);
    expect([hm(b.dayStart.toISOString()), hm(b.dayEnd.toISOString())]).toEqual(['05:11', '19:49']);
  });
  it('anchored wake and bedtime follow that day prayer times (offset may be negative)', () => {
    const b = dayBounds('2026-11-16', pr, { ...s, wake_prayer: 'fajr', wake_offset_min: -10, bedtime_prayer: 'isha', bedtime_offset_min: 90, target_bedtime: '22:30' });
    expect([hm(b.dayStart.toISOString()), hm(b.dayEnd.toISOString())]).toEqual(['05:01', '19:49']);
  });
  it('anchored but prayer times missing: falls back to the fixed rule', () => {
    const b = dayBounds('2026-11-16', undefined, { ...s, wake_prayer: 'fajr', bedtime_prayer: 'isha', target_bedtime: '22:30' });
    expect([hm(b.dayStart.toISOString()), hm(b.dayEnd.toISOString())]).toEqual(['05:00', '22:30']);
  });
});

describe('buildLedger standalone', () => {
  it('empty day: everything is free', () => {
    const l = buildLedger([], new Date('2026-11-16T08:00:00'), new Date('2026-11-16T10:00:00'), settings());
    expect([l.accounts, l.freeMin, l.crumbsMin, l.windowMin, l.balanced]).toEqual([{}, 120, 0, 120, true]);
  });
});
