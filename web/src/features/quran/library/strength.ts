// Member 3 (phase 4, round H) — strength bands for «محفوظي» (contracts/quran_reader.md §3). Pure; numbers only.
// `r` is the engine's value (permille, 1000 = the maximum); the engine is used, never copied or changed.
import { QURAN_ROWS } from '@/shared/quran/data';
import { DEFAULTS, segmentState, type QuranSettings, type QuranTest, type Segment } from '../engine/quranEngine';
import { positionOf } from '../ranges/ranges';

export type Band = 'solid' | 'due' | 'weak';
/** worst first: the order of «الأحوج أولاً» */
const RANK: Record<Band, number> = { weak: 0, due: 1, solid: 2 };

export function bandOf(r: number, failing: boolean): Band {
  if (failing || r < 700) return 'weak';
  return r < 900 ? 'due' : 'solid';
}

export const worstBand = (a: Band | null, b: Band): Band => (a === null || RANK[b] < RANK[a] ? b : a);

export interface RangedSegment extends Segment { ayah_to: number }
export interface SurahStrength { surah: number; band: Band; r: number }
export interface Overview {
  /** index = juz - 1; null = no segment there (gray) */
  juz: (Band | null)[];
  /** surahs that have segments, the neediest first: band, then lowest r, then surah number */
  surahs: SurahStrength[];
}

/** Takes live segments only (see toEngineSegments). */
export function overview(segments: RangedSegment[], tests: QuranTest[], today: string, settings?: Partial<QuranSettings> | null): Overview {
  const cfg: QuranSettings = { ...DEFAULTS, ...(settings ?? {}) };
  const juz: (Band | null)[] = Array.from({ length: 30 }, () => null);
  const surahs = new Map<number, SurahStrength>();
  for (const g of segments) {
    const st = segmentState(g, tests, today, cfg);
    const band = bandOf(st.r, st.failing);
    // a page may cross a juz boundary: the segment then counts in both
    const first = positionOf(QURAN_ROWS, g.surah, g.ayah_from)?.juz;
    const last = positionOf(QURAN_ROWS, g.surah, g.ayah_to)?.juz;
    if (first !== undefined && last !== undefined) {
      for (let j = first; j <= last; j++) juz[j - 1] = worstBand(juz[j - 1], band);
    }
    const s = surahs.get(g.surah);
    surahs.set(g.surah, { surah: g.surah, band: worstBand(s?.band ?? null, band), r: Math.min(s?.r ?? st.r, st.r) });
  }
  return { juz, surahs: [...surahs.values()].sort((a, b) => RANK[a.band] - RANK[b.band] || a.r - b.r || a.surah - b.surah) };
}
