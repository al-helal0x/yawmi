import { describe, expect, it } from 'vitest';
import type { SleepLog } from '@/shared/types/entities';
import { bedtimeKey, nightly, sleepMinutes, stdDev, summarize } from './sleepStats';

const log = (start: string, end: string, over: Partial<SleepLog> = {}): SleepLog => ({ id: start, user_id: 'u', created_at: '', updated_at: '', deleted_at: null, sleep_start: new Date(start).toISOString(), sleep_end: new Date(end).toISOString(), source: 'manual', quality: null, notes: null, ...over });

describe('sleep maths', () => {
  it('duration crosses midnight', () => { expect(sleepMinutes(log('2026-11-14T23:30:00', '2026-11-15T06:30:00'))).toBe(420); });
  it('bedtimeKey keeps midnight-crossing bedtimes contiguous', () => {
    const a = bedtimeKey(new Date('2026-11-14T23:30:00').toISOString());
    const b = bedtimeKey(new Date('2026-11-15T00:30:00').toISOString());
    expect(b - a).toBe(60);
  });
  it('stdDev', () => { expect(stdDev([2, 4, 4, 4, 5, 5, 7, 9])).toBeCloseTo(2); expect(stdDev([5])).toBe(0); });
  it('summary: needs two logs for regularity', () => {
    expect(summarize([log('2026-11-14T23:00:00', '2026-11-15T06:00:00')]).regularity).toBeNull();
  });
  it('summary: same bedtime = great, scattered = poor', () => {
    const steady = summarize([log('2026-11-14T23:00:00', '2026-11-15T06:00:00'), log('2026-11-15T23:00:00', '2026-11-16T07:00:00')]);
    expect(steady).toMatchObject({ count: 2, avgMin: 450, bedtimeStdMin: 0, regularity: 'great' });
    const messy = summarize([log('2026-11-14T21:00:00', '2026-11-15T05:00:00'), log('2026-11-15T02:30:00', '2026-11-15T09:00:00')]);
    expect(messy.regularity).toBe('poor');
  });
  it('ignores soft-deleted logs', () => {
    expect(summarize([log('2026-11-14T23:00:00', '2026-11-15T06:00:00', { deleted_at: 'x' })]).count).toBe(0);
  });
  it('nightly groups by wake-up date, sorted, trimmed', () => {
    const r = nightly([log('2026-11-15T23:00:00', '2026-11-16T07:00:00'), log('2026-11-14T23:00:00', '2026-11-15T06:30:00')], 14);
    expect(r).toEqual([{ date: '2026-11-15', hours: 7.5 }, { date: '2026-11-16', hours: 8 }]);
    expect(nightly(r.length ? [log('2026-11-14T23:00:00', '2026-11-15T06:30:00'), log('2026-11-15T23:00:00', '2026-11-16T07:00:00')] : [], 1)).toHaveLength(1);
  });
});
