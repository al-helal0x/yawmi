// OWNER: Member 2 — tests for prayer parsing, caching/fallback, next-prayer logic and Arabic formatting.
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { clearPrayerCache, fetchPrayerDay, normalizeHHMM, parseAladhanTimings, parseEdgeRow, prayerCacheKey } from './prayerApi';
import { nextPrayer } from './nextPrayer';
import { describeEnd, describeStart, formatClock, formatDuration } from '@/features/schedule/format';

const aladhanBody = { code: 200, data: { timings: { Fajr: '05:10 (EET)', Sunrise: '06:30 (EET)', Dhuhr: '11:40', Asr: '14:30 (EET)', Maghrib: '16:55', Isha: '18:20 (EET)', Imsak: '05:00' } } };
const Q = { dateISO: '2026-11-15', latitude: 21.4225, longitude: 39.8262, method: 3 };
const okFetch = () => vi.fn(async (_url: string) => ({ ok: true, status: 200, json: async () => aladhanBody }) as Response);

describe('normalizeHHMM', () => {
  it('strips suffixes and pads', () => {
    expect(normalizeHHMM('05:10 (EET)')).toBe('05:10');
    expect(normalizeHHMM('5:10')).toBe('05:10');
    expect(normalizeHHMM('18:20:00')).toBe('18:20');
  });
  it('rejects junk', () => {
    expect(normalizeHHMM('24:00')).toBeNull();
    expect(normalizeHHMM('12:75')).toBeNull();
    expect(normalizeHHMM('--:--')).toBeNull();
    expect(normalizeHHMM(undefined)).toBeNull();
  });
});

describe('parsers', () => {
  it('parseAladhanTimings maps the six prayers', () => {
    expect(parseAladhanTimings(aladhanBody)).toEqual({ fajr: '05:10', sunrise: '06:30', dhuhr: '11:40', asr: '14:30', maghrib: '16:55', isha: '18:20' });
  });
  it('returns null on malformed bodies', () => {
    expect(parseAladhanTimings({})).toBeNull();
    expect(parseAladhanTimings({ data: { timings: { Fajr: '05:10' } } })).toBeNull();
    expect(parseAladhanTimings(null)).toBeNull();
  });
  it('parseEdgeRow reads a prayer_cache row', () => {
    expect(parseEdgeRow({ id: 'x', fajr: '05:10', sunrise: '06:30', dhuhr: '11:40', asr: '14:30', maghrib: '16:55', isha: '18:20' })?.isha).toBe('18:20');
    expect(parseEdgeRow({ fajr: '05:10' })).toBeNull();
  });
});

describe('fetchPrayerDay', () => {
  beforeEach(() => clearPrayerCache());

  it('calls Aladhan with DD-MM-YYYY and the right params when no edge function is available', async () => {
    const f = okFetch();
    const row = await fetchPrayerDay(Q, { fetchImpl: f as unknown as typeof fetch, invokeEdge: null });
    expect(f).toHaveBeenCalledTimes(1);
    expect(f.mock.calls[0][0]).toBe('https://api.aladhan.com/v1/timings/15-11-2026?latitude=21.4225&longitude=39.8262&method=3');
    expect(row).toMatchObject({ date: '2026-11-15', method: 3, fajr: '05:10', isha: '18:20' });
  });

  it('prefers the edge function and does not hit Aladhan', async () => {
    const f = okFetch();
    const edge = vi.fn(async () => ({ id: 'row-1', fajr: '05:11', sunrise: '06:31', dhuhr: '11:41', asr: '14:31', maghrib: '16:56', isha: '18:21' }));
    const row = await fetchPrayerDay(Q, { fetchImpl: f as unknown as typeof fetch, invokeEdge: edge });
    expect(edge).toHaveBeenCalledWith({ date: '2026-11-15', latitude: 21.4225, longitude: 39.8262, method: 3 });
    expect(f).not.toHaveBeenCalled();
    expect(row.id).toBe('row-1');
    expect(row.fajr).toBe('05:11');
  });

  // Round E (contract phase4_field.md §7) replaced the old test «falls back to Aladhan when the edge function throws»:
  // a function failure must never send the coordinates to Aladhan. See prayerApi.noFallback.test.ts for the new behaviour.
  it('does not call Aladhan when the edge function throws or returns junk', async () => {
    const f = okFetch();
    await expect(fetchPrayerDay(Q, { fetchImpl: f as unknown as typeof fetch, invokeEdge: async () => { throw new Error('boom'); }, readSameDay: null })).rejects.toThrow();
    clearPrayerCache();
    await expect(fetchPrayerDay(Q, { fetchImpl: f as unknown as typeof fetch, invokeEdge: async () => ({ error: 'not_implemented' }), readSameDay: null })).rejects.toThrow();
    expect(f).not.toHaveBeenCalled();
  });

  it('caches per date/location/method', async () => {
    const f = okFetch();
    const deps = { fetchImpl: f as unknown as typeof fetch, invokeEdge: null };
    await fetchPrayerDay(Q, deps);
    await fetchPrayerDay({ ...Q, latitude: 21.4231 }, deps); // same ~1 km cell → cache hit
    expect(f).toHaveBeenCalledTimes(1);
    await fetchPrayerDay({ ...Q, method: 4 }, deps);          // different method → new fetch
    await fetchPrayerDay({ ...Q, dateISO: '2026-11-16' }, deps);
    expect(f).toHaveBeenCalledTimes(3);
    expect(prayerCacheKey(Q)).toBe('2026-11-15|21.42|39.83|3');
  });

  it('throws when every source fails', async () => {
    const bad = vi.fn(async (_url: string) => ({ ok: false, status: 502, json: async () => ({}) }) as Response);
    await expect(fetchPrayerDay(Q, { fetchImpl: bad as unknown as typeof fetch, invokeEdge: null })).rejects.toThrow();
  });
});

describe('nextPrayer', () => {
  const day = { date: '2026-11-15', fajr: '05:10', sunrise: '06:30', dhuhr: '11:40', asr: '14:30', maghrib: '16:55', isha: '18:20' } as const;
  const at = (t: string) => new Date(`2026-11-15T${t}:00`);
  it('before Fajr → Fajr', () => expect(nextPrayer(day, at('04:00'))).toMatchObject({ name: 'fajr', minutesLeft: 70, tomorrow: false }));
  it('skips sunrise: after Fajr → Dhuhr', () => expect(nextPrayer(day, at('06:00')).name).toBe('dhuhr'));
  it('between Asr and Maghrib → Maghrib', () => expect(nextPrayer(day, at('15:00'))).toMatchObject({ name: 'maghrib', minutesLeft: 115 }));
  it('exactly at a prayer time → the following one', () => expect(nextPrayer(day, at('11:40')).name).toBe('asr'));
  it('after Isha → tomorrow\'s Fajr', () => {
    const n = nextPrayer(day, at('21:00'));
    expect(n).toMatchObject({ name: 'fajr', tomorrow: true });
    expect(n.minutesLeft).toBe(8 * 60 + 10);
  });
});

describe('Arabic formatting', () => {
  it('formatDuration plural forms', () => {
    expect(formatDuration(5)).toBe('5 دقائق');
    expect(formatDuration(1)).toBe('دقيقة');
    expect(formatDuration(2)).toBe('دقيقتان');
    expect(formatDuration(15)).toBe('15 دقيقة');
    expect(formatDuration(60)).toBe('ساعة');
    expect(formatDuration(80)).toBe('ساعة و20 دقيقة');
    expect(formatDuration(120)).toBe('ساعتان');
    expect(formatDuration(260)).toBe('4 ساعات و20 دقيقة');
    expect(formatDuration(0)).toBe('0 دقيقة');
  });
  it('genitive dual after «بعد»', () => {
    expect(formatDuration(120, { genitive: true })).toBe('ساعتين');
    expect(formatDuration(2, { genitive: true })).toBe('دقيقتين');
  });
  it('formatClock is HH:MM', () => expect(formatClock(new Date(2026, 10, 15, 7, 5))).toBe('07:05'));
  it('describeStart / describeEnd', () => {
    expect(describeStart({ start_mode: 'fixed', start_time: '08:00', start_prayer: null, start_offset_min: 0 })).toBe('08:00');
    expect(describeStart({ start_mode: 'prayer_relative', start_time: null, start_prayer: 'fajr', start_offset_min: 20 })).toBe('بعد الفجر بـ 20 دقيقة');
    expect(describeStart({ start_mode: 'prayer_relative', start_time: null, start_prayer: 'dhuhr', start_offset_min: -10 })).toBe('قبل الظهر بـ 10 دقائق');
    expect(describeStart({ start_mode: 'prayer_relative', start_time: null, start_prayer: 'asr', start_offset_min: 0 })).toBe('عند العصر');
    expect(describeStart({ start_mode: 'after_previous', start_time: null, start_prayer: null, start_offset_min: 0 })).toBe('بعد الروتين السابق');
    expect(describeEnd({ end_mode: 'duration', end_time: null, end_prayer: null, end_offset_min: 0, duration_min: 120 })).toBe('لمدة ساعتين');
    expect(describeEnd({ end_mode: 'fixed', end_time: '13:30', end_prayer: null, end_offset_min: 0, duration_min: null })).toBe('13:30');
  });
});
