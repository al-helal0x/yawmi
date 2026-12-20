// OWNER: Member 2 — phase-2 engine tests: prayer-anchored events + fixed bedtime (contracts/algorithms.md §5, §6).
import { describe, expect, it } from 'vitest';
import vector from '../../../../../contracts/test_vectors/free_gaps_fixed_bedtime.json';
import { resolveDay } from './resolveRoutines';
import { computeGaps, dayBounds } from './computeGaps';
import { buildDay } from './buildDay';
import { anchoredTimes } from './anchor';
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const hm = (iso: string | Date) => {
  const d = new Date(iso);
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
};
const settings = (o: Partial<UserSettings> = {}): UserSettings => ({
  ...base, id: 's', display_name: null, locale: 'ar', timezone: 'UTC', city: null, latitude: 0, longitude: 0,
  prayer_method: 3, theme: 'system', week_start_day: 6, bedtime_after_isha_min: 90, safety_margin_pct: 10, bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: null, wake_offset_min: 0, trip_margin_min: 0 /* pre-Phase-3 vectors have no trip margins */, prayer_settings: null, field_mode: false, field_state: {}, ...o,
});
const prayerOf = (p: Record<string, string>, date: string): PrayerDay => ({ ...base, id: 'p', date, latitude: 0, longitude: 0, method: 3, ...p } as PrayerDay);
const event = (o: Partial<CalEvent> & { id: string; starts_at: string; ends_at: string }): CalEvent => ({
  ...base, title: o.id, kind: 'other', status: 'planned', place_id: null, routine_id: null, notes: null, is_exception: false, actual_start_at: null, actual_end_at: null, from_place_id: null, to_place_id: null, ...o,
});
const DATE = '2026-11-15';
const PRAYER = prayerOf({ fajr: '05:10', sunrise: '06:30', dhuhr: '11:40', asr: '14:30', maghrib: '16:55', isha: '18:20' }, DATE);
const at = (t: string, date = DATE) => new Date(`${date}T${t}:00`).toISOString();

describe('free_gaps_fixed_bedtime.json shared vector', () => {
  const v = vector as any;
  const routines: Routine[] = v.routines.map((r: any) => ({
    ...base, place_id: null, companion_goal_id: null, color: null, active: true, days_mask: null, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null, start_time: null, start_prayer: null, start_offset_min: 0,
    end_time: null, end_prayer: null, end_offset_min: 0, duration_min: null, ...r,
  }));
  const events: CalEvent[] = v.events.map((e: any) => event({ ...e, starts_at: new Date(e.starts_at).toISOString(), ends_at: new Date(e.ends_at).toISOString() }));
  const st = settings(v.settings);
  const pr = prayerOf(v.prayer, v.date);

  it('expected_blocks (anchored event moves to maghrib − 30, duration kept)', () => {
    const blocks = resolveDay(v.date, routines, events, pr, st);
    expect(blocks.map((b) => ({ title: b.title, start: hm(b.start), end: hm(b.end) }))).toEqual(v.expected_blocks);
  });

  it('expected_gaps (day ends at target_bedtime 23:00)', () => {
    const { blocks, gaps } = buildDay(v.date, routines, events, pr, st);
    expect(blocks).toHaveLength(6);
    expect(gaps.map((g) => ({ start: hm(g.start), end: hm(g.end), minutes: g.minutes, usableMinutes: g.usableMinutes }))).toEqual(v.expected_gaps);
  });
});

describe('prayer-anchored events', () => {
  const anchored = (o: Partial<CalEvent> = {}) => event({ id: 'e', starts_at: at('09:00'), ends_at: at('09:45'), anchor_prayer: 'maghrib', anchor_offset_min: -30, ...o });

  it('start = prayer + offset; end = start + stored duration (45 min)', () => {
    const [b] = resolveDay(DATE, [], [anchored()], PRAYER, settings());
    expect([hm(b.start), hm(b.end)]).toEqual(['16:25', '17:10']);
  });
  it('positive offset and zero offset', () => {
    expect(hm(resolveDay(DATE, [], [anchored({ anchor_offset_min: 15 })], PRAYER, settings())[0].start)).toBe('17:10');
    expect(hm(resolveDay(DATE, [], [anchored({ anchor_offset_min: undefined })], PRAYER, settings())[0].start)).toBe('16:55');
  });
  it('moves with the prayer times of the viewed day (different location/date)', () => {
    const later = prayerOf({ fajr: '05:20', sunrise: '06:40', dhuhr: '11:45', asr: '14:25', maghrib: '16:40', isha: '18:05' }, DATE);
    expect(hm(resolveDay(DATE, [], [anchored()], later, settings())[0].start)).toBe('16:10');
  });
  it('no prayer times available → stored starts_at/ends_at are used as-is', () => {
    const [b] = resolveDay(DATE, [], [anchored()], undefined as unknown as PrayerDay, settings());
    expect([hm(b.start), hm(b.end)]).toEqual(['09:00', '09:45']);
  });
  it('prayer entry present but empty/invalid → stored times', () => {
    const bad = { ...PRAYER, maghrib: '' } as PrayerDay;
    expect(hm(resolveDay(DATE, [], [anchored()], bad, settings())[0].start)).toBe('09:00');
  });
  it('the event day is the local date of starts_at', () => {
    const e = anchored({ starts_at: at('09:00', '2026-11-16'), ends_at: at('09:45', '2026-11-16') });
    expect(resolveDay(DATE, [], [e], PRAYER, settings())).toEqual([]);
    expect(resolveDay('2026-11-16', [], [e], PRAYER, settings())).toHaveLength(1);
  });
  it('non-anchored events are untouched', () => {
    const [b] = resolveDay(DATE, [], [event({ id: 'n', starts_at: at('09:00'), ends_at: at('09:45') })], PRAYER, settings());
    expect([hm(b.start), hm(b.end)]).toEqual(['09:00', '09:45']);
  });
  it('skipped anchored event: a skipped exception hides its routine and adds nothing', () => {
    const r: Routine = { ...base, id: 'r', title: 'r', kind: 'other', day_of_week: 7, sort_order: 1, start_mode: 'fixed', start_time: '16:00', start_prayer: null, start_offset_min: 0, end_mode: 'fixed', end_time: '17:00', end_prayer: null, end_offset_min: 0, duration_min: null, place_id: null, companion_goal_id: null, color: null, active: true, days_mask: null, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null };
    const ex = anchored({ routine_id: 'r', is_exception: true, status: 'skipped' });
    expect(resolveDay(DATE, [r], [ex], PRAYER, settings())).toEqual([]);
  });
  it('skipped (non-exception) anchored event occupies no time (rule W, contract §4b: ANY skipped event is not a block)', () => {
    expect(resolveDay(DATE, [], [anchored({ status: 'skipped' })], PRAYER, settings())).toEqual([]);
  });
  it('an anchored exception replaces its routine block at the recomputed time', () => {
    const r: Routine = { ...base, id: 'r', title: 'r', kind: 'other', day_of_week: 7, sort_order: 1, start_mode: 'fixed', start_time: '08:00', start_prayer: null, start_offset_min: 0, end_mode: 'fixed', end_time: '09:00', end_prayer: null, end_offset_min: 0, duration_min: null, place_id: null, companion_goal_id: null, color: null, active: true, days_mask: null, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null };
    const out = resolveDay(DATE, [r], [anchored({ routine_id: 'r', is_exception: true })], PRAYER, settings());
    expect(out.map((b) => [b.eventId, hm(b.start)])).toEqual([['e', '16:25']]);
  });
  it('anchoredTimes helper', () => {
    expect(anchoredTimes(DATE, PRAYER, 'fajr', 15, 30)).toMatchObject({});
    const t = anchoredTimes(DATE, PRAYER, 'fajr', 15, 30)!;
    expect([hm(t.start), hm(t.end)]).toEqual(['05:25', '05:55']);
    expect(anchoredTimes(DATE, undefined, 'fajr', 0, 30)).toBeNull();
    expect(anchoredTimes(DATE, PRAYER, null, 0, 30)).toBeNull();
  });
});

describe('dayBounds with target_bedtime (§6)', () => {
  const NONE = null; // explicit "no prayer times" (undefined would trigger the default parameter)
  const b = (target_bedtime: string | null | undefined, prayer: PrayerDay | null = PRAYER) =>
    dayBounds(DATE, prayer ?? undefined, { bedtime_after_isha_min: 90, target_bedtime });
  const fmt = (d: Date) => `${d.getDate()} ${hm(d)}`;

  it('bedtime ≥ 12:00 → same day', () => expect(fmt(b('23:00').dayEnd)).toBe('15 23:00'));
  it('bedtime = 12:00 exactly → same day', () => expect(fmt(b('12:00').dayEnd)).toBe('15 12:00'));
  it('bedtime after midnight (00:30) → next calendar day', () => expect(fmt(b('00:30').dayEnd)).toBe('16 00:30'));
  it('bedtime 11:59 → next day', () => expect(fmt(b('11:59').dayEnd)).toBe('16 11:59'));
  it('null / undefined / empty → isha + bedtime_after_isha_min', () => {
    for (const v of [null, undefined, '']) expect(fmt(b(v).dayEnd)).toBe('15 19:50');
  });
  it('invalid value is ignored (falls back to isha-based end)', () => {
    for (const v of ['25:99', 'abc', '7pm']) expect(fmt(b(v).dayEnd)).toBe('15 19:50');
  });
  it('dayStart stays Fajr', () => expect(hm(b('23:00').dayStart)).toBe('05:10'));
  it('no prayer times: start 05:00; end = bedtime if set, else 22:00', () => {
    expect([hm(b('23:00', NONE).dayStart), hm(b('23:00', NONE).dayEnd)]).toEqual(['05:00', '23:00']);
    expect(hm(b(null, NONE).dayEnd)).toBe('22:00');
  });
  it('a window ending after midnight yields gaps that cross midnight', () => {
    const { dayStart, dayEnd } = b('00:30');
    const gaps = computeGaps([], dayStart, dayEnd, 0);
    expect(gaps).toHaveLength(1);
    expect(gaps[0].minutes).toBe(19 * 60 + 20); // 05:10 → 00:30 next day
  });
});
