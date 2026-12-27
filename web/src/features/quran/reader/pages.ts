// Member 3 (phase 4, round H) — mushaf pages from the fixed rows [surah, ayah, page, juz, hizb, rub]. Pure; numbers only.
import { QURAN_ROWS } from '@/shared/quran/data';

export const PAGE_COUNT = 604;

export interface PageGroup { surah: number; from: number; to: number }
export interface PageInfo { page: number; juzFrom: number; juzTo: number; groups: PageGroup[] }

const pages = new Map<number, PageInfo>();
const surahStart = new Map<number, number>();
const juzStart = new Map<number, number>();

for (const [surah, ayah, page, juz] of QURAN_ROWS) {
  if (!surahStart.has(surah)) surahStart.set(surah, page);
  if (!juzStart.has(juz)) juzStart.set(juz, page);
  let info = pages.get(page);
  if (!info) { info = { page, juzFrom: juz, juzTo: juz, groups: [] }; pages.set(page, info); }
  info.juzTo = juz;
  const last = info.groups[info.groups.length - 1];
  if (last && last.surah === surah) last.to = ayah;
  else info.groups.push({ surah, from: ayah, to: ayah });
}

export const pageInfo = (page: number): PageInfo | null => pages.get(page) ?? null;
export const firstPageOfSurah = (surah: number): number | null => surahStart.get(surah) ?? null;
export const firstPageOfJuz = (juz: number): number | null => juzStart.get(juz) ?? null;

export const toArabicDigits = (n: number): string => String(n).replace(/\d/g, (d) => '٠١٢٣٤٥٦٧٨٩'[Number(d)]);

/** a page number 1..604 from typed text (Arabic digits accepted); null otherwise */
export function parsePage(raw: string | null): number | null {
  const t = (raw ?? '').trim().replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)));
  if (!/^\d+$/.test(t)) return null;
  const n = Number(t);
  return n >= 1 && n <= PAGE_COUNT ? n : null;
}

const ayahPages = new Map<string, number>();
for (const [surah, ayah, page] of QURAN_ROWS) ayahPages.set(`${surah}:${ayah}`, page);
export const pageOfAyah = (surah: number, ayah: number): number | null => ayahPages.get(`${surah}:${ayah}`) ?? null;
