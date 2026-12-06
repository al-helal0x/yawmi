// OWNER: Member 2 — Phase 3b engine tests. Judges: contracts/test_vectors/{day_rules,routine_trips}.json (rules W and T).
import { describe, expect, it } from 'vitest';
import dayRules from '../../../../../contracts/test_vectors/day_rules.json';
import trips from '../../../../../contracts/test_vectors/routine_trips.json';
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import { resolveDay } from './resolveRoutines';
import { buildDay } from './buildDay';
import { dayBounds } from './computeGaps';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const hm = (iso: string) => { const d = new Date(iso); return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; };
const settings = (o: Record<string, unknown> = {}): UserSettings => ({
  ...base, id: 's', display_name: null, locale: 'ar', timezone: 'UTC', city: null, latitude: 0, longitude: 0, prayer_method: 3, theme: 'system',
  week_start_day: 6, bedtime_after_isha_min: 90, safety_margin_pct: 10, bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: null,
  wake_offset_min: 0, trip_margin_min: 0, ...o,
} as UserSettings);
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
/** Minutes since 00:00 of `dateISO` (the vector's unit; may exceed 1440). */
const minSince = (dateISO: string, d: Date) => Math.round((d.getTime() - new Date(`${dateISO}T00:00:00`).getTime()) / 60000);

describe('day_rules.json (rule W — window start/end)', () => {
  const v = dayRules as any;
  const prayer = prayerDay(v.date, v.prayer_times[v.date]);
  for (const c of v.window_cases) {
    it(c.name, () => {
      const { dayStart, dayEnd } = dayBounds(v.date, prayer, c.settings);
      expect([minSince(v.date, dayStart), minSince(v.date, dayEnd)]).toEqual([c.expected_start_min, c.expected_end_min]);
    });
  }
  it('an invalid target_wake_time is ignored (falls back to Fajr)', () => {
    const { dayStart } = dayBounds(v.date, prayer, { bedtime_after_isha_min: 90, target_wake_time: '25:99' });
    expect(minSince(v.date, dayStart)).toBe(310);
  });
  it('wake_prayer without prayer times falls back to the fixed target_wake_time', () => {
    const { dayStart } = dayBounds(v.date, undefined, { bedtime_after_isha_min: 90, target_wake_time: '05:30', wake_prayer: 'fajr', wake_offset_min: 10 });
    expect(minSince(v.date, dayStart)).toBe(330);
  });
  it('buildDay uses the same window (gaps start at target_wake_time)', () => {
    const d = buildDay(v.date, [], [], prayer, settings({ target_wake_time: '05:30' }));
    expect(hm(d.dayStart.toISOString())).toBe('05:30');
    expect(d.ledger.windowMin).toBe(1190 - 330);
  });
});

describe('day_rules.json (skipped events occupy no time)', () => {
  const v = dayRules as any;
  const sk = v.skipped_case;
  const prayer = prayerDay(v.date, v.prayer_times[v.date]);
  const events: CalEvent[] = sk.events.map(event);
  it('resolveDay: no block', () => expect(blocksOf(resolveDay(v.date, sk.routines.map(routine), events, prayer, settings()))).toEqual(sk.expected_blocks));
  it('buildDay: not in gaps, not in the ledger, still listed as skipped for the UI', () => {
    const d = buildDay(v.date, [], events, prayer, settings());
    expect(d.blocks).toEqual([]);
    expect(d.ledger.accounts).toEqual({});
    expect(d.ledger.freeMin + d.ledger.crumbsMin).toBe(d.ledger.windowMin);
    expect(d.gaps).toHaveLength(1); // the whole window stays free — 10:00-11:00 is not carved out
    expect(d.skipped.map((e) => e.id)).toEqual(['e-sk']);
  });
  it('a done event of the same shape DOES occupy time (control)', () => {
    const d = buildDay(v.date, [], [{ ...events[0], status: 'done' }], prayer, settings());
    expect(d.blocks).toHaveLength(1);
    expect(d.ledger.accounts.other).toBe(60);
    expect(d.skipped).toEqual([]);
  });
  it('a deleted skipped event is not listed', () => {
    expect(buildDay(v.date, [], [{ ...events[0], deleted_at: '2026-11-01' }], prayer, settings()).skipped).toEqual([]);
  });
});

describe('routine_trips.json (rule T — trip legs glued to a routine)', () => {
  const v = trips as any;
  const routines: Routine[] = v.routines.map(routine);
  const events: CalEvent[] = v.events.map(event);
  for (const c of v.cases) {
    it(c.date, () => {
      const out = resolveDay(c.date, routines, events, prayerDay(c.date, v.prayer_times[c.date]), settings());
      expect(blocksOf(out)).toEqual(c.expected_blocks);
    });
  }
  const day = (date: string, rs: Routine[], evs: CalEvent[] = [], st = settings()) =>
    resolveDay(date, rs, evs, prayerDay(date, { fajr: '05:10' }), st);
  const uni = routine({ id: 'u', title: 'U', kind: 'university', day_of_week: 1, days_mask: 65, start_time: '08:35', end_time: '13:30' });
  const leg = (o: Record<string, unknown>) => routine({ id: 'l', title: 'L', kind: 'commute', start_mode: 'after_previous', end_mode: 'duration', duration_min: 60, anchor_routine_id: 'u', learn: false, ...o });

  it('legs do not run on days the anchor does not run, whatever their own days_mask says', () => {
    expect(day('2026-11-17', [uni, leg({ id: 'l', anchor_side: 'before', days_mask: 127 })])).toEqual([]); // a Tuesday
  });
  it('a leg never takes part in the after_previous chain', () => {
    const chain = routine({ id: 'c', title: 'C', day_of_week: 7, days_mask: 64, sort_order: 5, start_mode: 'after_previous', end_mode: 'duration', duration_min: 30 });
    const out = day('2026-11-15', [uni, leg({ anchor_side: 'after', sort_order: 2 }), chain]);
    expect(blocksOf(out)).toEqual([['U', '08:35', '13:30'], ['C', '13:30', '14:00'], ['L', '13:30', '14:30']]);
    expect(out.find((x) => x.routineId === 'c')?.start).toBe(out.find((x) => x.routineId === 'u')?.end); // C follows U (13:30), not the leg (14:30)
  });
  it('an inactive leg, or one paused on that weekday, is hidden', () => {
    expect(day('2026-11-15', [uni, leg({ anchor_side: 'after', active: false })]).map((b) => b.title)).toEqual(['U']);
    expect(day('2026-11-15', [uni, leg({ anchor_side: 'after', day_overrides: { '7': { active: false } } })]).map((b) => b.title)).toEqual(['U']);
    expect(day('2026-11-16', [uni, leg({ anchor_side: 'after', day_overrides: { '7': { active: false } } })]).map((b) => b.title)).toEqual(['U', 'L']);
  });
  it('a soft-deleted leg disappears; a soft-deleted anchor orphans its legs', () => {
    expect(day('2026-11-15', [uni, leg({ anchor_side: 'after', deleted_at: '2026-11-01' })]).map((b) => b.title)).toEqual(['U']);
    expect(day('2026-11-15', [{ ...uni, deleted_at: '2026-11-01' }, leg({ anchor_side: 'after' })])).toEqual([]);
  });
  it('one level only: an anchor that is itself a leg orphans its own leg', () => {
    const second = routine({ id: 'm', title: 'M', kind: 'commute', end_mode: 'duration', duration_min: 20, anchor_routine_id: 'l', anchor_side: 'after' });
    expect(day('2026-11-15', [uni, leg({ anchor_side: 'after' }), second]).map((b) => b.title)).toEqual(['U', 'L']);
  });
  it('only active and duration_min are honoured in a leg\'s own day_overrides', () => {
    const l = leg({ anchor_side: 'after', day_overrides: { '7': { duration_min: 90, end_time: '23:00', start_time: '01:00' } } });
    expect(blocksOf(day('2026-11-15', [uni, l]))).toContainEqual(['L', '13:30', '15:00']);
  });
  it('the leg follows the anchor\'s learned shift (rule L)', () => {
    // Sunday finish 20 min early twice -> shift (floor((2*S+n)/(2n))) moves the anchor end, the after-leg follows it
    const done = (id: string, d: string) => event({ id, routine_id: 'u', is_exception: true, status: 'done', title: 'U', kind: 'university', starts_at: `${d}T08:35`, ends_at: `${d}T13:30`, actual_start_at: `${d}T08:35`, actual_end_at: `${d}T13:10` });
    const plain = blocksOf(day('2026-11-22', [uni, leg({ anchor_side: 'after' })]));
    const learned = blocksOf(day('2026-11-22', [uni, leg({ anchor_side: 'after' })], [done('d1', '2026-11-08'), done('d2', '2026-11-15')]));
    expect(plain).toContainEqual(['L', '13:30', '14:30']);
    const [, s, e] = learned.find((b) => b[0] === 'L')!;
    expect(s < '13:30').toBe(true);   // earlier than the baseline anchor end
    expect(e).not.toBe('14:30');
  });
  it('margins (rule M) apply to a leg like any commute block and use the leg\'s own margin', () => {
    const l = leg({ anchor_side: 'before', margin_min: 10 });
    const d = buildDay('2026-11-15', [uni, l], [], prayerDay('2026-11-15', { fajr: '05:10', isha: '18:20' }), settings({ trip_margin_min: 15 }));
    const marginMin = d.ledger.accounts.margin ?? 0;
    expect(marginMin).toBe(10); // 10 before the leg (07:35-07:25 is free) ; the 'after' margin is clipped by the university block
  });
  it('an own-skipped exception on that date hides only that leg', () => {
    const ex = event({ id: 'x', routine_id: 'l', is_exception: true, status: 'skipped', starts_at: '2026-11-15T13:30', ends_at: '2026-11-15T14:30' });
    const both = [uni, leg({ id: 'l', anchor_side: 'after' }), leg({ id: 'k', title: 'K', anchor_side: 'before' })];
    expect(day('2026-11-15', both, [ex]).map((b) => b.title).sort()).toEqual(['K', 'U']);
  });
});
