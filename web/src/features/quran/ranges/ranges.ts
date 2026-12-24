// Member 3 (phase 4, round F) — Quran positions and range splitting (contracts/quran_memory.md §2). Numbers only, no Quran text.
// Pure: the rows of contracts/quran_positions.json are passed in as [surah, ayah, page, juz, hizb, rub]; nothing is read from a file here.
// Judged by contracts/test_vectors/quran_ranges.json (same logic as tools/quran_reference.py position_of / split_range).
export type QuranRow = ReadonlyArray<number>;
export interface QuranPosition { page: number; juz: number; hizb: number; rub: number }
export interface QuranSegmentRange { surah: number; page: number; ayah_from: number; ayah_to: number; halves: 1 | 2 }

const SURAH = 0, AYAH = 1, PAGE = 2, JUZ = 3, HIZB = 4, RUB = 5;

/** per-rows lookup tables, built once for a given rows array */
interface Index { byKey: Map<number, QuranRow>; pageTotal: Map<number, number> }
const cache = new WeakMap<ReadonlyArray<QuranRow>, Index>();
const key = (surah: number, ayah: number) => surah * 1000 + ayah; // ayah ≤ 286 < 1000
function indexOf(rows: ReadonlyArray<QuranRow>): Index {
  let ix = cache.get(rows);
  if (!ix) {
    ix = { byKey: new Map(), pageTotal: new Map() };
    for (const r of rows) {
      ix.byKey.set(key(r[SURAH], r[AYAH]), r);
      ix.pageTotal.set(r[PAGE], (ix.pageTotal.get(r[PAGE]) ?? 0) + 1);
    }
    cache.set(rows, ix);
  }
  return ix;
}

/** page / juz / hizb / rub of an ayah, or null for an unknown (surah, ayah). */
export function positionOf(rows: ReadonlyArray<QuranRow>, surah: number, ayah: number): QuranPosition | null {
  const r = indexOf(rows).byKey.get(key(surah, ayah));
  return r ? { page: r[PAGE], juz: r[JUZ], hizb: r[HIZB], rub: r[RUB] } : null;
}

/**
 * One segment per (page, surah) covering [surahFrom:ayahFrom .. surahTo:ayahTo] inclusive, in order.
 * `halves` = 1 when the segment holds at most half of the ayat of its page, else 2. null for an unknown or reversed range.
 */
export function splitRange(rows: ReadonlyArray<QuranRow>, surahFrom: number, ayahFrom: number, surahTo: number, ayahTo: number): QuranSegmentRange[] | null {
  const ix = indexOf(rows);
  if (!ix.byKey.has(key(surahFrom, ayahFrom)) || !ix.byKey.has(key(surahTo, ayahTo))) return null;
  const a = key(surahFrom, ayahFrom), b = key(surahTo, ayahTo);
  if (a > b) return null;
  const out: { surah: number; page: number; ayah_from: number; ayah_to: number }[] = [];
  for (const r of rows) {
    const k = key(r[SURAH], r[AYAH]);
    if (k < a || k > b) continue;
    const last = out[out.length - 1];
    if (last && last.page === r[PAGE] && last.surah === r[SURAH]) last.ayah_to = r[AYAH];
    else out.push({ surah: r[SURAH], page: r[PAGE], ayah_from: r[AYAH], ayah_to: r[AYAH] });
  }
  return out.map((g) => ({ ...g, halves: ((g.ayah_to - g.ayah_from + 1) * 2 <= (ix.pageTotal.get(g.page) ?? 0) ? 1 : 2) as 1 | 2 }));
}
