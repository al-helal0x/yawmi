import { describe, expect, it } from 'vitest';
import positions from '../../../../../contracts/quran_positions.json';
import vec from '../../../../../contracts/test_vectors/quran_ranges.json';
import { positionOf, splitRange } from './ranges';

const rows = positions.rows as number[][];

describe('quran_ranges.json — positionOf', () => {
  for (const c of vec.positions) it(`${c.surah}:${c.ayah}`, () => { expect(positionOf(rows, c.surah, c.ayah)).toEqual(c.expected); });
});
describe('quran_ranges.json — splitRange', () => {
  for (const c of vec.ranges) it(`${c.from.join(':')} → ${c.to.join(':')}`, () => { expect(splitRange(rows, c.from[0], c.from[1], c.to[0], c.to[1])).toEqual(c.expected); });
});

describe('quran_positions.json integrity', () => {
  it('6236 rows, no duplicates, 114 surahs', () => {
    expect(rows).toHaveLength(6236);
    expect(new Set(rows.map((r) => `${r[0]}:${r[1]}`)).size).toBe(6236);
    expect(new Set(rows.map((r) => r[0])).size).toBe(114);
    expect(rows.every((r) => r.length === 6 && r.every(Number.isInteger))).toBe(true);
  });
  it('every surah has ayat 1..n in order', () => {
    const last = new Map<number, number>();
    for (const [s, a] of rows) { expect(a).toBe((last.get(s) ?? 0) + 1); last.set(s, a); }
  });
  it('pages 1..604, juz 1..30, hizb 1..60, rub 1..240: all present and non-decreasing', () => {
    for (const [col, max] of [[2, 604], [3, 30], [4, 60], [5, 240]] as const) {
      const seen = new Set<number>();
      let prev = 0;
      for (const r of rows) { expect(r[col]).toBeGreaterThanOrEqual(prev); prev = r[col]; seen.add(r[col]); }
      expect(seen.size).toBe(max);
      expect([Math.min(...seen), Math.max(...seen)]).toEqual([1, max]);
    }
  });
  it('rows are in (surah, ayah) order', () => {
    for (let i = 1; i < rows.length; i++) expect(rows[i][0] * 1000 + rows[i][1]).toBeGreaterThan(rows[i - 1][0] * 1000 + rows[i - 1][1]);
  });
});

describe('splitRange properties', () => {
  it('the whole Quran is covered exactly once, one segment per (page, surah), each inside one page and one surah', () => {
    const segs = splitRange(rows, 1, 1, 114, 6)!;
    expect(segs.reduce((n, g) => n + g.ayah_to - g.ayah_from + 1, 0)).toBe(6236);
    expect(new Set(segs.map((g) => `${g.page}:${g.surah}`)).size).toBe(segs.length);
    expect(new Set(segs.map((g) => g.page)).size).toBe(604);
  });
  it('a single ayah, and unknown / reversed ranges', () => {
    expect(splitRange(rows, 2, 255, 2, 255)).toEqual([expect.objectContaining({ surah: 2, ayah_from: 255, ayah_to: 255, halves: 1 })]);
    expect(splitRange(rows, 2, 1, 2, 287)).toBeNull();
    expect(splitRange(rows, 0, 1, 2, 5)).toBeNull();
    expect(splitRange(rows, 3, 1, 2, 5)).toBeNull();
  });
  it('rows are passed in: a different table gives its own answer (no file is read)', () => {
    const tiny = [[1, 1, 1, 1, 1, 1], [1, 2, 1, 1, 1, 1], [1, 3, 2, 1, 1, 1]];
    expect(positionOf(tiny, 1, 3)).toEqual({ page: 2, juz: 1, hizb: 1, rub: 1 });
    expect(positionOf(tiny, 2, 1)).toBeNull();
    expect(splitRange(tiny, 1, 1, 1, 3)).toEqual([
      { surah: 1, page: 1, ayah_from: 1, ayah_to: 2, halves: 2 }, { surah: 1, page: 2, ayah_from: 3, ayah_to: 3, halves: 2 }]);
  });
});
