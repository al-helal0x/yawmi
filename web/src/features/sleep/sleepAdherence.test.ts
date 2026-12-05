import { describe, expect, it } from 'vitest';
import vector from '../../../../contracts/test_vectors/sleep_adherence.json';
import anchorVec from '../../../../contracts/test_vectors/sleep_anchor.json';
import { adherenceBetween, bedtimeTargetFor, nightDateOf, sleepAdherence, targetSleepMinutes } from './sleepAdherence';

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const vec = vector as any;

describe('sleepAdherence — contracts/test_vectors/sleep_adherence.json', () => {
  vec.cases.forEach((c: { description: string; settings: Record<string, unknown>; logs: { sleep_start: string; sleep_end: string }[]; expected: Record<string, unknown> & { nights: unknown[] } }, i: number) => {
    it(`case ${i + 1}: ${c.description.slice(0, 50)}`, () => {
      const r = sleepAdherence(c.settings as never, c.logs);
      const { nights, ...summary } = c.expected;
      expect(r.nights).toHaveLength(nights.length);
      nights.forEach((n, k) => expect(r.nights[k]).toMatchObject(n as object));
      expect(r).toMatchObject(summary);
    });
  });

  it('case 2 has no wake fields (no target_wake_time)', () => {
    const c = vec.cases[1];
    const r = sleepAdherence(c.settings, c.logs);
    expect(r.wake_met_nights).toBeUndefined();
    expect(r.nights[0].wake_dev_min).toBeUndefined();
  });
});

describe('sleepAdherence — extra rules', () => {
  const S = { target_bedtime: '23:00', bedtime_tolerance_min: 30, target_wake_time: null };
  it('no target_bedtime → no bedtime fields (§4.7) but nights are still listed', () => {
    const r = sleepAdherence({ target_bedtime: null }, [{ sleep_start: '2026-11-09T23:10', sleep_end: '2026-11-10T05:20' }]);
    expect(r.tracked_nights).toBe(1);
    expect(r.bedtime_rate_pct).toBeUndefined(); expect(r.bedtime_streak).toBeUndefined(); expect(r.nights[0].bedtime_dev_min).toBeUndefined();
  });
  it('symmetric tolerance: too early is also a miss; exactly on the limit is met', () => {
    const r = sleepAdherence(S, [
      { sleep_start: '2026-11-09T22:30', sleep_end: '2026-11-10T05:30' },   // -30 met
      { sleep_start: '2026-11-10T22:29', sleep_end: '2026-11-11T05:30' },   // -31 miss
    ]);
    expect(r.nights.map((n) => n.bedtime_met)).toEqual([true, false]);
  });
  it('a missing night breaks the streak (calendar-consecutive)', () => {
    const r = sleepAdherence(S, ['2026-11-09', '2026-11-11', '2026-11-12'].map((d) => ({ sleep_start: `${d}T23:00`, sleep_end: `${d.slice(0, 8)}${String(Number(d.slice(8)) + 1).padStart(2, '0')}T06:00` })));
    expect(r.bedtime_streak).toBe(2);
  });
  it('soft-deleted logs and naps are ignored; empty input is safe', () => {
    expect(sleepAdherence(S, [{ sleep_start: '2026-11-09T23:00', sleep_end: '2026-11-10T06:00', deleted_at: 'x' }]).tracked_nights).toBe(0);
    const r = sleepAdherence(S, []);
    expect(r).toMatchObject({ tracked_nights: 0, bedtime_met_nights: 0, bedtime_streak: 0 });
    expect(r.bedtime_rate_pct).toBeUndefined();
  });
  it('rate rounds .5 up (1 of 8 = 12.5 → 13)', () => {
    const logs = Array.from({ length: 8 }, (_, i) => ({ sleep_start: `2026-11-${String(10 + i).padStart(2, '0')}T${i === 0 ? '23:00' : '23:59'}`, sleep_end: `2026-11-${String(11 + i).padStart(2, '0')}T08:00` }));
    expect(sleepAdherence(S, logs).bedtime_rate_pct).toBe(13);
  });
  it('helpers', () => {
    expect(nightDateOf(new Date('2026-11-12T00:20'))).toBe('2026-11-11');
    expect(nightDateOf(new Date('2026-11-12T12:00'))).toBe('2026-11-12');
    expect(bedtimeTargetFor('2026-11-13', '00:30')?.getDate()).toBe(14);
    expect(bedtimeTargetFor('2026-11-13', '23:00')?.getDate()).toBe(13);
    expect(targetSleepMinutes({ target_bedtime: '23:00', target_wake_time: '05:30' })).toBe(390);
    expect(targetSleepMinutes({ target_bedtime: '23:00' })).toBeNull();
  });
  it('adherenceBetween limits nights to the window', () => {
    const c = vec.cases[0];
    const r = adherenceBetween(c.settings, c.logs, '2026-11-10', '2026-11-11');
    expect(r.nights.map((n) => n.night_date)).toEqual(['2026-11-10', '2026-11-11']);
    expect(r.bedtime_rate_pct).toBe(0);
  });
});

describe('Rule S — contracts/test_vectors/sleep_anchor.json', () => {
  const v = anchorVec as unknown as { prayer_times: Record<string, { fajr: string; isha: string }>; settings_anchored: never; settings_fixed: never; logs: { sleep_start: string; sleep_end: string }[]; expected_anchored: object[]; expected_fixed: object[] };
  it('anchored targets follow each night\'s prayer times', () => {
    const r = sleepAdherence(v.settings_anchored, v.logs, v.prayer_times);
    expect(r.nights).toHaveLength(2);
    v.expected_anchored.forEach((e, i) => expect(r.nights[i]).toMatchObject(e));
  });
  it('fixed targets (prayer = null) ignore prayer times', () => {
    const r = sleepAdherence(v.settings_fixed, v.logs, v.prayer_times);
    v.expected_fixed.forEach((e, i) => expect(r.nights[i]).toMatchObject(e));
  });
  it('anchored but prayer time unknown → falls back to the fixed target', () => {
    const r = sleepAdherence(v.settings_anchored, v.logs, {});
    v.expected_fixed.forEach((e, i) => expect(r.nights[i]).toMatchObject(e));
  });
  it('anchor without any fixed target and no prayer times → no target fields', () => {
    const r = sleepAdherence({ bedtime_prayer: 'isha', bedtime_offset_min: 90, target_bedtime: null, target_wake_time: null }, v.logs, {});
    expect(r.nights[0].bedtime_dev_min).toBeUndefined();
  });
});
