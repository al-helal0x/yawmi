// Member 3 (phase 4, round H) — surah details, numbers only.
import { describe, expect, it } from 'vitest';
import type { QuranSegmentRow, QuranTestRow } from '@/shared/types/entities';
import { parseSurah, surahDetail } from './surahDetail';

const seg = (id: string, surah: number, page: number, ayah_from: number, extra: Partial<QuranSegmentRow> = {}) =>
  ({ id, surah, page, ayah_from, ayah_to: ayah_from + 4, halves: 2, rating10: 100, memorized_on: '2026-12-20', is_new: false, deleted_at: null, ...extra }) as QuranSegmentRow;
const test = (id: string, segment_id: string, tested_on: string, errors: number, error_ayat: number[], extra: Partial<QuranTestRow> = {}) =>
  ({ id, segment_id, tested_on, at: `${tested_on}T08:00:00Z`, errors, start: null, other: false, error_ayat, deleted_at: null, ...extra }) as QuranTestRow;

describe('surah details', () => {
  const today = '2026-12-26';
  it('keeps the live segments of that surah, ordered by page', () => {
    const d = surahDetail(2, [seg('b', 2, 3, 6), seg('a', 2, 2, 1), seg('x', 2, 4, 17, { deleted_at: 'x' }), seg('o', 3, 50, 1)], [], today);
    expect(d.segments.map((m) => m.row.id)).toEqual(['a', 'b']);
    expect(d.segments[0]).toMatchObject({ lastTested: null, errorAyat: [] });
  });
  it('shows the latest recording date and every noted ayah once', () => {
    const d = surahDetail(2, [seg('a', 2, 2, 1)], [
      test('t2', 'a', '2026-12-24', 0, [3, 2]), test('t1', 'a', '2026-12-22', 1, [2]),
      test('gone', 'a', '2026-12-25', 1, [5], { deleted_at: 'x' }), test('later', 'a', '2027-01-01', 1, [4]),
    ], today);
    expect(d.segments[0]).toMatchObject({ lastTested: '2026-12-24', errorAyat: [2, 3] });
  });
  it('the surah takes its weakest segment; no segments, no band', () => {
    const d = surahDetail(2, [seg('a', 2, 2, 1), seg('b', 2, 3, 6)], [test('t', 'b', today, 20, [])], today);
    expect(d.segments.map((m) => m.band)).toEqual(['solid', 'weak']);
    expect(d.band).toBe('weak');
    expect(surahDetail(2, [], [], today).band).toBeNull();
  });
  it('reads the surah number from the address', () => {
    expect([parseSurah('1'), parseSurah('114')]).toEqual([1, 114]);
    for (const bad of ['0', '115', '2.5', 'x', '', undefined]) expect(parseSurah(bad)).toBeNull();
  });
});
