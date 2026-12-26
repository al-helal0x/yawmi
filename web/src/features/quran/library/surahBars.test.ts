import { describe, expect, it } from 'vitest';
import type { QuranSegmentRow } from '@/shared/types/entities';
import { strings as s } from './strings';
import { barParts, daysBetween, juzSpan } from './surahBars';

const row = (surah: number, ayah_from: number, ayah_to: number, halves = 2) => ({ surah, ayah_from, ayah_to, halves }) as QuranSegmentRow;

describe('surah card', () => {
  it('orders the bar weakest first and sizes it by half pages; absent bands are left out', () => {
    expect(barParts([{ band: 'solid', row: row(68, 1, 5, 1) }, { band: 'weak', row: row(68, 6, 9) }, { band: 'solid', row: row(68, 10, 12) }]))
      .toEqual([{ band: 'weak', halves: 2 }, { band: 'solid', halves: 3 }]);
    expect(barParts([])).toEqual([]);
  });
  it('gives the juz of the memorized ayat', () => {
    expect(juzSpan([{ row: row(68, 1, 16) }])).toEqual([29, 29]);
    expect(juzSpan([{ row: row(2, 1, 5) }, { row: row(2, 280, 286) }])).toEqual([1, 3]);
    expect(juzSpan([])).toBeNull();
  });
});

describe('how long ago', () => {
  it('counts calendar days across a year boundary', () => {
    expect(daysBetween('2026-12-31', '2027-01-01')).toBe(1);
    expect(daysBetween('2027-01-01', '2027-01-15')).toBe(14);
  });
  it('words the count in Arabic', () => {
    expect([0, 1, 2, 5, 14, 100, 103].map(s.lastTestedAgo)).toEqual(['آخر تسميع اليوم', 'آخر تسميع أمس', 'آخر تسميع قبل يومين',
      'آخر تسميع قبل 5 أيام', 'آخر تسميع قبل 14 يوماً', 'آخر تسميع قبل 100 يوم', 'آخر تسميع قبل 103 أيام']);
  });
});
