// Member 3 (phase 4, round H) — strength bands and the juz / surah overview.
import { describe, expect, it } from 'vitest';
import { bandOf, overview, worstBand, type RangedSegment } from './strength';

describe('bands', () => {
  it('≥ 90% solid, 70–89% due, < 70% or failing weak', () => {
    expect([1000, 900, 899, 700, 699, 0].map((r) => bandOf(r, false))).toEqual(['solid', 'solid', 'due', 'due', 'weak', 'weak']);
    expect(bandOf(1000, true)).toBe('weak');
  });
  it('keeps the weakest band', () => {
    expect(worstBand(null, 'solid')).toBe('solid');
    expect(worstBand('solid', 'due')).toBe('due');
    expect(worstBand('weak', 'solid')).toBe('weak');
  });
});

const seg = (id: string, surah: number, page: number, ayah_from: number, ayah_to: number, memorized_on = '2026-12-25'): RangedSegment =>
  ({ id, surah, page, ayah_from, ayah_to, halves: 2, rating10: 100, memorized_on });

describe('overview', () => {
  const today = '2026-12-25';
  it('nothing memorized: 30 gray juz and no surahs', () => {
    const o = overview([], [], today);
    expect(o.juz).toHaveLength(30);
    expect(o.juz.every((b) => b === null)).toBe(true);
    expect(o.surahs).toEqual([]);
  });
  it('a juz and a surah take their weakest segment; the neediest surah comes first', () => {
    const segments = [seg('a', 1, 1, 1, 7), seg('b', 2, 2, 1, 5), seg('c', 2, 3, 6, 16, '2020-01-01')];
    const o = overview(segments, [], today);
    expect(o.juz[0]).toBe('weak');
    expect(o.juz[1]).toBeNull();
    expect(o.surahs.map((s) => [s.surah, s.band])).toEqual([[2, 'weak'], [1, 'solid']]);
  });
  it('a failing last recitation makes the segment weak', () => {
    const o = overview([seg('a', 1, 1, 1, 7)], [{ id: 't', segment: 'a', tested_on: today, at: `${today}T08:00:00.000Z`, errors: 20 }], today);
    expect(o.surahs[0].band).toBe('weak');
  });
  it('a segment crossing a juz boundary counts in both', () => {
    // page 121 holds 5:77..5:83; juz 7 begins at 5:82
    const o = overview([seg('a', 5, 121, 77, 83)], [], today);
    expect([o.juz[5], o.juz[6], o.juz[7]]).toEqual(['solid', 'solid', null]);
  });
});
