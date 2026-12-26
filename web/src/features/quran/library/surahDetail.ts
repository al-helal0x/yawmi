// Member 3 (phase 4, round H) — what «تفاصيل السورة» shows for one surah (contracts/quran_reader.md §3). Pure; numbers only.
import type { QuranSegmentRow, QuranTestRow } from '@/shared/types/entities';
import { DEFAULTS, segmentState, type QuranSettings } from '../engine/quranEngine';
import { toEngineSegments, toEngineTests } from '../ward/wardLogic';
import { bandOf, worstBand, type Band } from './strength';

export interface SegmentDetail {
  row: QuranSegmentRow;
  band: Band;
  /** date of the latest recording, or null when there is none yet */
  lastTested: string | null;
  /** every ayah noted in any recording of this segment, ascending, without repeats */
  errorAyat: number[];
}
export interface SurahDetail { band: Band | null; segments: SegmentDetail[] }

/** «12» from the address → 12; null unless it is a surah number 1..114 */
export function parseSurah(raw: string | undefined): number | null {
  if (!raw || !/^\d+$/.test(raw)) return null;
  const n = Number(raw);
  return n >= 1 && n <= 114 ? n : null;
}

export function surahDetail(surah: number, rows: QuranSegmentRow[], testRows: QuranTestRow[], today: string, settings?: Partial<QuranSettings> | null): SurahDetail {
  const cfg: QuranSettings = { ...DEFAULTS, ...(settings ?? {}) };
  const mine = rows.filter((r) => r.surah === surah && !r.deleted_at).sort((a, b) => a.page - b.page || a.ayah_from - b.ayah_from);
  const tests = toEngineTests(testRows);
  let band: Band | null = null;
  const segments = toEngineSegments(mine).map((g, i) => {
    const row = mine[i];
    const st = segmentState(g, tests, today, cfg);
    const own = testRows.filter((t) => t.segment_id === row.id && !t.deleted_at && t.tested_on <= today);
    const detail: SegmentDetail = {
      row,
      band: bandOf(st.r, st.failing),
      lastTested: own.reduce<string | null>((max, t) => (max === null || t.tested_on > max ? t.tested_on : max), null),
      errorAyat: [...new Set(own.flatMap((t) => t.error_ayat ?? []))].sort((a, b) => a - b),
    };
    band = worstBand(band, detail.band);
    return detail;
  });
  return { band, segments };
}
