// OWNER: Member 2 — contract phase4_field.md §7: no silent fallback to Aladhan.
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { clearPrayerCache, fetchPrayerDay } from './prayerApi';

const Q = { dateISO: '2026-12-21', latitude: 21.4225, longitude: 39.8262, method: 3 };
const row = { id: 'cache-1', fajr: '05:11', sunrise: '06:31', dhuhr: '11:41', asr: '14:31', maghrib: '16:56', isha: '18:21' };
const failing = async () => { throw new Error('function down'); };

beforeEach(() => clearPrayerCache());

describe('prayer-times function fails', () => {
  it('uses the stored row of the SAME date and never calls Aladhan', async () => {
    const aladhan = vi.fn();
    const read = vi.fn(async () => row);
    const got = await fetchPrayerDay(Q, { fetchImpl: aladhan as unknown as typeof fetch, invokeEdge: failing, readSameDay: read });
    expect(read).toHaveBeenCalledWith('2026-12-21');
    expect([got.id, got.fajr, got.date]).toEqual(['cache-1', '05:11', '2026-12-21']);
    expect(aladhan).not.toHaveBeenCalled();
  });
  it('without a stored row it throws (no blocks for that date) and never calls Aladhan', async () => {
    const aladhan = vi.fn();
    await expect(fetchPrayerDay(Q, { fetchImpl: aladhan as unknown as typeof fetch, invokeEdge: failing, readSameDay: async () => null })).rejects.toThrow();
    await expect(fetchPrayerDay(Q, { fetchImpl: aladhan as unknown as typeof fetch, invokeEdge: failing, readSameDay: async () => { throw new Error('rls'); } })).rejects.toThrow();
    expect(aladhan).not.toHaveBeenCalled();
  });
  it('a junk stored row counts as no row', async () => {
    await expect(fetchPrayerDay(Q, { invokeEdge: failing, readSameDay: async () => ({ fajr: 'x' }) })).rejects.toThrow();
  });
  it('the stored row is not memoised: the next call asks the function again', async () => {
    const edge = vi.fn().mockRejectedValueOnce(new Error('down')).mockResolvedValueOnce({ ...row, id: 'fresh', fajr: '05:12' });
    const first = await fetchPrayerDay(Q, { invokeEdge: edge, readSameDay: async () => row });
    const second = await fetchPrayerDay(Q, { invokeEdge: edge, readSameDay: async () => row });
    expect([first.fajr, second.fajr, edge.mock.calls.length]).toEqual(['05:11', '05:12', 2]);
  });
});

describe('Demo (no function)', () => {
  it('still reads Aladhan directly', async () => {
    const f = vi.fn(async () => ({ ok: true, json: async () => ({ data: { timings: { Fajr: '05:10', Sunrise: '06:30', Dhuhr: '11:40', Asr: '14:30', Maghrib: '16:55', Isha: '18:20' } } }) }));
    const got = await fetchPrayerDay(Q, { fetchImpl: f as unknown as typeof fetch, invokeEdge: null });
    expect([got.fajr, f.mock.calls.length]).toEqual(['05:10', 1]);
  });
});
