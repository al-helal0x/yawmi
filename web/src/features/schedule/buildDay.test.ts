// OWNER: Member 2 — tests for the glue helpers around the engine and the date helpers.
import { describe, expect, it } from 'vitest';
import { buildDay, buildTimeline, dayTotals, gapRemaining } from './engine/buildDay';
import { addDaysISO, isValidISODate, weekDates, weekStartISOFor } from './dates';
import type { PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import type { Gap } from '@/shared/types/engine';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const settings: UserSettings = { ...base, id: 's', display_name: null, locale: 'ar', timezone: 'UTC', city: null, latitude: 0, longitude: 0, prayer_method: 3, theme: 'system', week_start_day: 6, bedtime_after_isha_min: 90, safety_margin_pct: 10, bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: null, wake_offset_min: 0, trip_margin_min: 0 /* pre-Phase-3 vectors have no trip margins */, prayer_settings: null, field_mode: false, field_state: {} };
const prayer = { ...base, id: 'p', date: '2026-11-15', latitude: 0, longitude: 0, method: 3, fajr: '05:10', sunrise: '06:30', dhuhr: '11:40', asr: '14:30', maghrib: '16:55', isha: '18:20' } as PrayerDay;
const r = (o: Partial<Routine> & { id: string }): Routine => ({
  ...base, title: o.id, kind: 'other', day_of_week: 7, sort_order: 0, start_mode: 'fixed', start_time: null, start_prayer: null, start_offset_min: 0,
  end_mode: 'fixed', end_time: null, end_prayer: null, end_offset_min: 0, duration_min: null, place_id: null, companion_goal_id: null, color: null, active: true, days_mask: null, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null, ...o,
});

describe('buildDay', () => {
  const routines = [
    r({ id: 'uni', kind: 'university', start_time: '08:00', end_time: '12:00' }),
    r({ id: 'trip', kind: 'commute', sort_order: 1, start_time: '12:00', end_mode: 'duration', duration_min: 60 }),
  ];
  it('returns blocks, gaps and the Fajr→Isha+bedtime window', () => {
    const d = buildDay('2026-11-15', routines, [], prayer, settings);
    expect(d.blocks).toHaveLength(2);
    expect(d.gaps.map((g) => g.minutes)).toEqual([170, 410]); // 05:10→08:00 = 170 ; 13:00→19:50 = 410
  });
  it('works without prayer times (fallback window, prayer-relative routines skipped)', () => {
    const d = buildDay('2026-11-15', [...routines, r({ id: 'p', sort_order: 2, start_mode: 'prayer_relative', start_prayer: 'fajr', end_mode: 'duration', duration_min: 5 })], [], undefined, settings);
    expect(d.blocks).toHaveLength(2);
    expect(d.gaps[0].minutes).toBe(180); // 05:00 → 08:00
  });
  it('dayTotals sums gaps and commute minutes', () => {
    const d = buildDay('2026-11-15', routines, [], prayer, settings);
    expect(dayTotals(d.blocks, d.gaps)).toMatchObject({ commuteMin: 60, blocksCount: 2, freeMin: 170 + 410 });
  });
});

describe('buildTimeline', () => {
  it('interleaves by start time', () => {
    const d = buildDay('2026-11-15', [r({ id: 'uni', start_time: '08:00', end_time: '12:00' })], [], prayer, settings);
    expect(buildTimeline(d.blocks, d.gaps).map((i) => i.type)).toEqual(['gap', 'block', 'gap']);
  });
});

describe('gapRemaining', () => {
  const gap: Gap = { start: new Date('2026-11-15T10:00:00').toISOString(), end: new Date('2026-11-15T12:00:00').toISOString(), minutes: 120, usableMinutes: 108 };
  const at = (t: string) => new Date(`2026-11-15T${t}:00`);
  it('before start → the full gap', () => expect(gapRemaining(gap, at('09:00'), 10)).toEqual({ minutes: 120, usableMinutes: 108, inProgress: false }));
  it('in progress → remainder with the safety margin re-applied', () => expect(gapRemaining(gap, at('11:00'), 10)).toEqual({ minutes: 60, usableMinutes: 54, inProgress: true }));
  it('after end → null', () => { expect(gapRemaining(gap, at('12:00'), 10)).toBeNull(); expect(gapRemaining(gap, at('13:00'), 10)).toBeNull(); });
});

describe('dates', () => {
  it('addDaysISO crosses month / year boundaries', () => {
    expect(addDaysISO('2026-11-30', 1)).toBe('2026-12-01');
    expect(addDaysISO('2026-12-31', 1)).toBe('2027-01-01');
    expect(addDaysISO('2026-03-01', -1)).toBe('2026-02-28');
  });
  it('isValidISODate', () => {
    expect(isValidISODate('2026-11-15')).toBe(true);
    expect(isValidISODate('2026-02-30')).toBe(false);
    expect(isValidISODate('15-11-2026')).toBe(false);
    expect(isValidISODate(null)).toBe(false);
  });
  it('week starts on the configured day (Saturday=6)', () => {
    expect(weekStartISOFor('2026-11-15', 6)).toBe('2026-11-14'); // Sunday → previous Saturday
    expect(weekStartISOFor('2026-11-14', 6)).toBe('2026-11-14');
    expect(weekStartISOFor('2026-11-15', 7)).toBe('2026-11-15'); // Sunday start
    expect(weekStartISOFor('2026-11-15', 1)).toBe('2026-11-09'); // Monday start
  });
  it('weekDates gives 7 consecutive days', () => {
    expect(weekDates('2026-11-14')).toEqual(['2026-11-14', '2026-11-15', '2026-11-16', '2026-11-17', '2026-11-18', '2026-11-19', '2026-11-20']);
  });
});
