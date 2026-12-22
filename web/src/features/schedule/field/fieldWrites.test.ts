// OWNER: Member 2 — what each answer writes (contract §4, §5) and the helpers around it.
import { describe, expect, it } from 'vitest';
import type { CalEvent } from '@/shared/types/entities';
import { hhmmOn } from '@/shared/lib/time';
import type { FieldDetail } from './fieldItems';
import { appendMeasurements, MEASURE_CAP, MEASURE_KEY, prayerMeasurements, readMeasurements } from './measureLog';
import { departureTime, planBlockWrites, prayerEventPayload, skippedRefs, sleepWindow, wakeTime, withSkipped } from './fieldWrites';
import { stableId } from './uuid';

const D = '2026-12-21';
const at = (t: string, d = D) => hhmmOn(d, t);
const block = (o: Partial<Extract<FieldDetail, { type: 'block' }>> = {}) => ({ type: 'block', routineId: 'r1', dateISO: D, title: 'محاضرة', kind: 'university', start: at('09:00'), end: at('10:30'), occurrence: null, ...o }) as Extract<FieldDetail, { type: 'block' }>;

describe('stableId', () => {
  it('is deterministic, UUID-shaped and different per seed', () => {
    expect(stableId('a|event')).toBe(stableId('a|event'));
    expect(stableId('a|event')).not.toBe(stableId('a|activity'));
    expect(stableId('x')).toMatch(/^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/);
  });
});

describe('planBlockWrites', () => {
  it('planned, ended now: done with the real times, no activity', () => {
    const w = planBlockWrites(block(), 'planned', { choice: 'now' }, at('10:15'))!;
    expect(w.action).toEqual({ type: 'editTimes', start: '09:00', end: '10:15' });
    expect(w.activity).toBeNull();
  });
  it('planned, ended at the planned end / at a chosen time', () => {
    expect(planBlockWrites(block(), 'planned', { choice: 'planned_end' }, at('12:00'))!.action).toEqual({ type: 'editTimes', start: '09:00', end: '10:30' });
    expect(planBlockWrites(block(), 'planned', { choice: 'at', at: '10:05' }, at('12:00'))!.action).toEqual({ type: 'editTimes', start: '09:00', end: '10:05' });
  });
  it('other / outside: the block is skipped and ONE activity covers the real interval, with a stable id', () => {
    const w = planBlockWrites(block(), 'other', { choice: 'at', at: '10:00' }, at('12:00'))!;
    expect(w.action).toEqual({ type: 'skip' });
    expect(w.activity).toEqual({ id: stableId(`r1:${D}|activity`), startedAt: at('09:00').toISOString(), minutes: 60 });
    expect(planBlockWrites(block(), 'outside', { choice: 'at', at: '10:00' }, at('13:00'))!.activity!.id).toBe(w.activity!.id);   // a second answer updates, never duplicates
  });
  it('an empty interval writes no activity (the block is still skipped)', () => {
    const w = planBlockWrites(block(), 'other', { choice: 'at', at: '09:00' }, at('12:00'))!;
    expect([w.action, w.activity]).toEqual([{ type: 'skip' }, null]);
  });
  it('an unreadable «at» time writes nothing', () => {
    expect(planBlockWrites(block(), 'planned', { choice: 'at', at: '25:99' }, at('12:00'))).toBeNull();
    expect(planBlockWrites(block(), 'planned', { choice: 'at' }, at('12:00'))).toBeNull();
  });
  it('a block of yesterday uses yesterday as its day', () => {
    const y = '2026-12-20';
    const w = planBlockWrites(block({ dateISO: y, start: at('21:00', y), end: at('22:00', y) }), 'other', { choice: 'planned_end' }, at('08:00'))!;
    expect(w.activity).toMatchObject({ startedAt: at('21:00', y).toISOString(), minutes: 60 });
  });
});

describe('prayer', () => {
  const detail = (event: CalEvent | null = null) => ({ type: 'prayer', prayer: 'dhuhr', plannedStart: at('11:42'), plannedEnd: at('12:20'), event }) as Extract<FieldDetail, { type: 'prayer' }>;
  it('departure choices', () => {
    const now = at('11:50');
    expect(departureTime({ kind: 'now' }, now, D)).toEqual(now);
    expect(departureTime({ kind: 'before', minutes: 10 }, now, D)).toEqual(at('11:40'));
    expect(departureTime({ kind: 'at', hhmm: '11:45' }, now, D)).toEqual(at('11:45'));
    expect([departureTime({ kind: 'at', hhmm: 'zz' }, now, D), departureTime({ kind: 'home' }, now, D)]).toEqual([null, null]);
  });
  it('the departure event has the SAME planned times as the generated block and a stable id', () => {
    const p = prayerEventPayload(detail(), D, { departAt: at('11:48'), doneAt: null, home: false });
    expect(p).toMatchObject({ id: stableId(`${D}:dhuhr|event`), kind: 'prayer', status: 'planned', starts_at: at('11:42').toISOString(), ends_at: at('12:20').toISOString(),
      actual_start_at: at('11:48').toISOString(), actual_end_at: null, routine_id: null });
  });
  it('«prayed at home»: done, no actual times', () => {
    expect(prayerEventPayload(detail(), D, { departAt: null, doneAt: null, home: true })).toMatchObject({ status: 'done', actual_start_at: null, actual_end_at: null });
  });
  it('«done» keeps the departure of the existing event and reuses its id', () => {
    const ev = { id: 'ev-1', title: 'صلاة الظهر', actual_start_at: at('11:48').toISOString(), place_id: null, notes: null } as CalEvent;
    expect(prayerEventPayload(detail(ev), D, { departAt: null, doneAt: at('12:15'), home: false }))
      .toMatchObject({ id: 'ev-1', status: 'done', actual_start_at: at('11:48').toISOString(), actual_end_at: at('12:15').toISOString() });
  });
  const stored = { venues: { mosque_home: { prep_min: 4, walk_min: 8, prayer_min: 10, return_min: 8 } } };
  it('measurements: the time away is split by the current minutes of the venue; nothing without a departure', () => {
    const m = prayerMeasurements({ prayer: 'dhuhr', isoDow: 2, departMin: 0, doneMin: 40, stored, at: at('12:20') });
    expect(m.map((x) => [x.kind, x.minutes])).toEqual([['walk', 12], ['prayer', 15], ['return', 13]]);
    expect(m.every((x) => x.venue === 'mosque_home' && x.prayer === 'dhuhr')).toBe(true);
    expect(prayerMeasurements({ prayer: 'dhuhr', isoDow: 2, departMin: null, doneMin: 40, stored, at: at('12:20') })).toEqual([]);
    expect(prayerMeasurements({ prayer: 'dhuhr', isoDow: 2, departMin: 40, doneMin: 40, stored, at: at('12:20') })).toEqual([]);
  });
  it('the log is local, appended, capped, and a broken storage never throws', () => {
    const mem: Record<string, string> = {};
    const s = { getItem: (k: string) => mem[k] ?? null, setItem: (k: string, v: string) => { mem[k] = v; } };
    const one = { kind: 'walk' as const, minutes: 5, venue: 'mosque_home', prayer: 'asr' as const, at: '2026-12-21T10:00:00.000Z' };
    appendMeasurements([one], s);
    appendMeasurements(Array.from({ length: MEASURE_CAP + 10 }, () => one), s);
    expect(readMeasurements(s)).toHaveLength(MEASURE_CAP);
    expect(Object.keys(mem)).toEqual([MEASURE_KEY]);
    expect(() => appendMeasurements([one], { getItem: () => { throw new Error('x'); }, setItem: () => { throw new Error('x'); } })).not.toThrow();
    expect(readMeasurements({ getItem: () => '{oops', setItem: () => {} })).toEqual([]);
  });
});

describe('wake and skipped', () => {
  it('sleep_start = the planned bedtime of the previous night, else sleep_end − 480', () => {
    const wake = at('05:30');
    expect(sleepWindow(wake, at('22:30', '2026-12-20'))).toEqual({ sleep_start: at('22:30', '2026-12-20').toISOString(), sleep_end: wake.toISOString() });
    expect(sleepWindow(wake, null).sleep_start).toBe(at('21:30', '2026-12-20').toISOString());
    expect(sleepWindow(wake, at('02:00', '2026-12-20')).sleep_start).toBe(at('21:30', '2026-12-20').toISOString());   // more than 16 h: not a night
    expect(sleepWindow(wake, at('06:00')).sleep_start).toBe(at('21:30', '2026-12-20').toISOString());                 // bedtime after the wake time
  });
  it('wakeTime reads HH:MM', () => { expect([wakeTime('06:05', D), wakeTime('x', D)]).toEqual([at('06:05'), null]); });
  it('skipped: adds the ref, drops entries older than 14 days, keeps other keys', () => {
    const now = new Date('2026-12-21T10:00:00Z');
    const out = withSkipped({ other: 1, skipped: { old: '2026-12-01T00:00:00Z', fresh: '2026-12-15T00:00:00Z', junk: 5 } }, 'r1:2026-12-21', now);
    expect(out).toEqual({ other: 1, skipped: { fresh: '2026-12-15T00:00:00Z', 'r1:2026-12-21': now.toISOString() } });
    expect(skippedRefs(out)).toEqual(['fresh', 'r1:2026-12-21']);
    expect([skippedRefs(null), skippedRefs({ skipped: [] })]).toEqual([[], []]);
  });
});
