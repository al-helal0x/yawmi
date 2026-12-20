// OWNER: Member 2 — engine tests, including the shared vector contracts/test_vectors/free_gaps.json.
import { describe, it, expect } from 'vitest';
import vector from '../../../../../contracts/test_vectors/free_gaps.json';
import { resolveDay } from './resolveRoutines';
import { computeGaps, dayBounds } from './computeGaps';
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import type { ResolvedBlock } from '@/shared/types/engine';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const hm = (iso: string) => {
  const d = new Date(iso);
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
};
const settings = (o: Partial<UserSettings> = {}): UserSettings => ({
  ...base, id: 's', display_name: null, locale: 'ar', timezone: 'UTC', city: null, latitude: 0, longitude: 0,
  prayer_method: 3, theme: 'system', week_start_day: 6, bedtime_after_isha_min: 90, safety_margin_pct: 10,
  bedtime_prayer: null, bedtime_offset_min: 0, wake_prayer: null, wake_offset_min: 0, trip_margin_min: 0 /* pre-Phase-3 vectors have no trip margins */, prayer_settings: null, field_mode: false, field_state: {}, ...o,
});
const prayerOf = (p: Record<string, string>, date: string): PrayerDay => ({
  ...base, id: 'p', date, latitude: 0, longitude: 0, method: 3, ...p,
} as PrayerDay);
const routine = (o: Partial<Routine> & { id: string }): Routine => ({
  ...base, title: o.id, kind: 'other', day_of_week: 7, sort_order: 0,
  start_mode: 'fixed', start_time: null, start_prayer: null, start_offset_min: 0,
  end_mode: 'fixed', end_time: null, end_prayer: null, end_offset_min: 0,
  duration_min: null, place_id: null, companion_goal_id: null, color: null, active: true,
  days_mask: null, day_overrides: {}, from_place_id: null, to_place_id: null, margin_min: null, learn: true, anchor_routine_id: null, anchor_side: null, ...o,
});
const event = (o: Partial<CalEvent> & { id: string; starts_at: string; ends_at: string }): CalEvent => ({
  ...base, title: o.id, kind: 'other', status: 'planned', place_id: null, routine_id: null, notes: null, is_exception: false, actual_start_at: null, actual_end_at: null, from_place_id: null, to_place_id: null, ...o,
});
const at = (date: string, t: string) => new Date(`${date}T${t}:00`).toISOString();

const DATE = '2026-11-15'; // Sunday (ISO dow 7)
const prayer = prayerOf({ fajr: '05:10', sunrise: '06:30', dhuhr: '11:40', asr: '14:30', maghrib: '16:55', isha: '18:20' }, DATE);

describe('free_gaps.json shared vector', () => {
  const v = vector as any;
  const routines: Routine[] = v.routines.map((r: any) => routine({
    start_prayer: null, end_time: null, start_time: null, duration_min: null, companion_goal_id: null, ...r,
  }));
  const st = settings(v.settings);
  const pr = prayerOf(v.prayer, v.date);

  it('expected_blocks', () => {
    const blocks = resolveDay(v.date, routines, [], pr, st);
    expect(blocks.map((b) => ({ title: b.title, start: hm(b.start), end: hm(b.end) }))).toEqual(v.expected_blocks);
  });

  it('expected_gaps', () => {
    const blocks = resolveDay(v.date, routines, [], pr, st);
    const { dayStart, dayEnd } = dayBounds(v.date, pr, st);
    const gaps = computeGaps(blocks, dayStart, dayEnd, st.safety_margin_pct);
    expect(gaps.map((g) => ({ start: hm(g.start), end: hm(g.end), minutes: g.minutes, usableMinutes: g.usableMinutes }))).toEqual(v.expected_gaps);
  });

  it('carries companionGoalId to the commute block', () => {
    const blocks = resolveDay(v.date, routines, [], pr, st);
    expect(blocks.find((b) => b.title === 'مواصلات للجامعة')?.companionGoalId).toBe('g1');
  });
});

describe('resolveDay', () => {
  const st = settings();
  it('ignores other weekdays, inactive and soft-deleted routines', () => {
    const rs = [
      routine({ id: 'mon', day_of_week: 1, start_time: '08:00', end_time: '09:00' }),
      routine({ id: 'off', start_time: '08:00', end_time: '09:00', active: false }),
      routine({ id: 'del', start_time: '08:00', end_time: '09:00', deleted_at: 'x' }),
      routine({ id: 'ok', start_time: '10:00', end_time: '11:00' }),
    ];
    expect(resolveDay(DATE, rs, [], prayer, st).map((b) => b.title)).toEqual(['ok']);
  });

  it('crosses midnight when end <= start', () => {
    const b = resolveDay(DATE, [routine({ id: 'night', start_time: '23:00', end_time: '01:00' })], [], prayer, st)[0];
    expect(hm(b.start)).toBe('23:00');
    expect(hm(b.end)).toBe('01:00');
    expect(new Date(b.end).getTime() - new Date(b.start).getTime()).toBe(2 * 3600_000);
  });

  it('supports prayer-relative start and end with negative offsets', () => {
    const b = resolveDay(DATE, [routine({
      id: 'p', start_mode: 'prayer_relative', start_prayer: 'dhuhr', start_offset_min: -10,
      end_mode: 'prayer_relative', end_prayer: 'asr', end_offset_min: -30,
    })], [], prayer, st)[0];
    expect([hm(b.start), hm(b.end)]).toEqual(['11:30', '14:00']);
  });

  it('after_previous follows sort_order, not array order', () => {
    const rs = [
      routine({ id: 'b', sort_order: 2, start_mode: 'after_previous', end_mode: 'duration', duration_min: 30 }),
      routine({ id: 'a', sort_order: 1, start_time: '08:00', end_mode: 'duration', duration_min: 60 }),
    ];
    const out = resolveDay(DATE, rs, [], prayer, st);
    expect(out.map((b) => [b.title, hm(b.start), hm(b.end)])).toEqual([['a', '08:00', '09:00'], ['b', '09:00', '09:30']]);
  });

  it('drops after_previous with no previous block, and invalid routines, without throwing', () => {
    const rs = [
      routine({ id: 'first', sort_order: 1, start_mode: 'after_previous', end_mode: 'duration', duration_min: 30 }),
      routine({ id: 'no-time', sort_order: 2, start_time: null, end_time: '10:00' }),
      routine({ id: 'no-dur', sort_order: 3, start_time: '10:00', end_mode: 'duration', duration_min: null }),
      routine({ id: 'no-prayer', sort_order: 4, start_mode: 'prayer_relative', start_prayer: null, end_time: '12:00' }),
    ];
    expect(resolveDay(DATE, rs, [], prayer, st)).toEqual([]);
  });

  it('tolerates missing prayer times (prayer-relative blocks are dropped, fixed ones stay)', () => {
    const rs = [
      routine({ id: 'p', sort_order: 1, start_mode: 'prayer_relative', start_prayer: 'fajr', end_mode: 'duration', duration_min: 10 }),
      routine({ id: 'f', sort_order: 2, start_time: '09:00', end_time: '10:00' }),
    ];
    expect(resolveDay(DATE, rs, [], undefined as unknown as PrayerDay, st).map((b) => b.title)).toEqual(['f']);
  });

  it('adds same-day events as-is and ignores other days / deleted ones', () => {
    const evs = [
      event({ id: 'today', starts_at: at(DATE, '12:00'), ends_at: at(DATE, '13:00'), kind: 'work' }),
      event({ id: 'other-day', starts_at: at('2026-11-16', '12:00'), ends_at: at('2026-11-16', '13:00') }),
      event({ id: 'deleted', starts_at: at(DATE, '15:00'), ends_at: at(DATE, '16:00'), deleted_at: 'x' }),
    ];
    const out = resolveDay(DATE, [], evs, prayer, st);
    expect(out.map((b) => [b.title, b.eventId, b.kind, hm(b.start), hm(b.end)])).toEqual([['today', 'today', 'work', '12:00', '13:00']]);
  });

  it('exception event replaces its routine block for that day', () => {
    const rs = [routine({ id: 'r', start_time: '08:00', end_time: '09:00' })];
    const ex = event({ id: 'e', routine_id: 'r', is_exception: true, starts_at: at(DATE, '10:00'), ends_at: at(DATE, '11:00') });
    const out = resolveDay(DATE, rs, [ex], prayer, st);
    expect(out.map((b) => [b.eventId, hm(b.start)])).toEqual([['e', '10:00']]);
  });

  it('skipped exception hides the routine block and adds nothing', () => {
    const rs = [routine({ id: 'r', start_time: '08:00', end_time: '09:00' })];
    const ex = event({ id: 'e', routine_id: 'r', is_exception: true, status: 'skipped', starts_at: at(DATE, '08:00'), ends_at: at(DATE, '09:00') });
    expect(resolveDay(DATE, rs, [ex], prayer, st)).toEqual([]);
  });

  it('hiding a routine does not shift the after_previous chain', () => {
    const rs = [
      routine({ id: 'a', sort_order: 1, start_time: '08:00', end_mode: 'duration', duration_min: 60 }),
      routine({ id: 'b', sort_order: 2, start_mode: 'after_previous', end_mode: 'duration', duration_min: 30 }),
    ];
    const ex = event({ id: 'e', routine_id: 'a', is_exception: true, status: 'skipped', starts_at: at(DATE, '08:00'), ends_at: at(DATE, '09:00') });
    expect(resolveDay(DATE, rs, [ex], prayer, st).map((b) => [b.title, hm(b.start)])).toEqual([['b', '09:00']]);
  });

  it('result is sorted by start', () => {
    const rs = [routine({ id: 'late', start_time: '15:00', end_time: '16:00' })];
    const evs = [event({ id: 'early', starts_at: at(DATE, '07:00'), ends_at: at(DATE, '08:00') })];
    expect(resolveDay(DATE, rs, evs, prayer, st).map((b) => b.title)).toEqual(['early', 'late']);
  });
});

describe('computeGaps', () => {
  const blk = (s: string, e: string, kind: ResolvedBlock['kind'] = 'other'): ResolvedBlock => ({
    routineId: null, eventId: null, title: 't', kind, start: at(DATE, s), end: at(DATE, e), placeId: null, companionGoalId: null,
  });
  const win = (s: string, e: string) => [new Date(`${DATE}T${s}:00`), new Date(`${DATE}T${e}:00`)] as const;
  const out = (g: ReturnType<typeof computeGaps>) => g.map((x) => [hm(x.start), hm(x.end), x.minutes, x.usableMinutes]);

  it('no blocks → one gap for the whole window', () => {
    expect(out(computeGaps([], ...win('06:00', '10:00'), 10))).toEqual([['06:00', '10:00', 240, 216]]);
  });

  it('merges overlapping and touching blocks', () => {
    const g = computeGaps([blk('08:00', '09:30'), blk('09:00', '10:00'), blk('10:00', '11:00')], ...win('06:00', '12:00'), 0);
    expect(out(g)).toEqual([['06:00', '08:00', 120, 120], ['11:00', '12:00', 60, 60]]);
  });

  it('a block fully inside another does not create extra gaps', () => {
    const g = computeGaps([blk('08:00', '12:00'), blk('09:00', '10:00')], ...win('08:00', '14:00'), 0);
    expect(out(g)).toEqual([['12:00', '14:00', 120, 120]]);
  });

  it('drops gaps shorter than minGapMin (default 15) and honors a custom value', () => {
    const blocks = [blk('08:00', '09:00'), blk('09:10', '10:00'), blk('10:20', '11:00')];
    expect(out(computeGaps(blocks, ...win('08:00', '11:00'), 0))).toEqual([['10:00', '10:20', 20, 20]]);
    expect(out(computeGaps(blocks, ...win('08:00', '11:00'), 0, 5)).length).toBe(2);
    expect(computeGaps(blocks, ...win('08:00', '11:00'), 0, 30)).toEqual([]);
  });

  it('exactly minGapMin is kept', () => {
    expect(computeGaps([blk('08:00', '09:00')], ...win('08:00', '09:15'), 0)).toHaveLength(1);
  });

  it('floors usableMinutes', () => {
    // 25 min * 90% = 22.5 → 22
    expect(computeGaps([], ...win('08:00', '08:25'), 10)[0].usableMinutes).toBe(22);
  });

  it('clips blocks that start before / end after the window', () => {
    const g = computeGaps([blk('05:00', '07:00'), blk('11:00', '13:00')], ...win('06:00', '12:00'), 0);
    expect(out(g)).toEqual([['07:00', '11:00', 240, 240]]);
  });

  it('sleep and commute blocks occupy time (never become free gaps)', () => {
    const g = computeGaps([blk('06:00', '08:00', 'sleep'), blk('08:00', '10:00', 'commute')], ...win('06:00', '12:00'), 0);
    expect(out(g)).toEqual([['10:00', '12:00', 120, 120]]);
  });

  it('window ending past midnight works (dayEnd on the next day)', () => {
    const start = new Date(`${DATE}T20:00:00`);
    const end = new Date(`${DATE}T20:00:00`); end.setHours(end.getHours() + 6); // 02:00 next day
    const g = computeGaps([blk('22:00', '23:00')], start, end, 0);
    expect(g.map((x) => x.minutes)).toEqual([120, 180]);
  });

  it('empty or inverted window → []', () => {
    expect(computeGaps([], ...win('10:00', '10:00'), 0)).toEqual([]);
    expect(computeGaps([], ...win('12:00', '10:00'), 0)).toEqual([]);
  });
});

describe('dayBounds', () => {
  it('Fajr → Isha + bedtime', () => {
    const { dayStart, dayEnd } = dayBounds(DATE, prayer, { bedtime_after_isha_min: 90 });
    expect([hm(dayStart.toISOString()), hm(dayEnd.toISOString())]).toEqual(['05:10', '19:50']);
  });
  it('falls back to 05:00–22:00 when prayer is missing', () => {
    const { dayStart, dayEnd } = dayBounds(DATE, undefined, { bedtime_after_isha_min: 90 });
    expect([hm(dayStart.toISOString()), hm(dayEnd.toISOString())]).toEqual(['05:00', '22:00']);
  });
});
