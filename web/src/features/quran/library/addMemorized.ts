// Member 3 (phase 4, round G) — preparing «إضافة المحفوظ» (contracts/quran_ui.md §3). Pure; numbers only.
// splitRange gives the segments; overlapping live ones are skipped; nothing is saved here.
import { halfUp } from '../engine/quranEngine';
import { splitRange, type QuranRow, type QuranSegmentRange } from '../ranges/ranges';

export interface AddInput { fromSurah: number; fromAyah: number; toSurah: number; toAyah: number; rating: number; isNew: boolean; today: string }
export interface ExistingSegment { surah: number; page: number; ayah_from: number; ayah_to: number; deleted_at?: string | null }
export type SegmentPayload = { surah: number; ayah_from: number; ayah_to: number; page: number; halves: 1 | 2; rating10: number; memorized_on: string; is_new: boolean };

export type AddPlan =
  | { ok: false; reason: 'range' | 'rating' }
  | { ok: true; toAdd: SegmentPayload[]; skipped: QuranSegmentRange[] };

/** same surah, same page, and at least one shared ayah */
export const overlaps = (a: { surah: number; page: number; ayah_from: number; ayah_to: number }, b: { surah: number; page: number; ayah_from: number; ayah_to: number }): boolean =>
  a.surah === b.surah && a.page === b.page && a.ayah_from <= b.ayah_to && b.ayah_from <= a.ayah_to;

export const isRating = (n: number): boolean => Number.isInteger(n) && n >= 0 && n <= 10;

export function prepareAdd(rows: ReadonlyArray<QuranRow>, existing: ExistingSegment[], i: AddInput): AddPlan {
  if (!isRating(i.rating)) return { ok: false, reason: 'rating' };
  const parts = splitRange(rows, i.fromSurah, i.fromAyah, i.toSurah, i.toAyah);
  if (!parts || parts.length === 0) return { ok: false, reason: 'range' };
  const live = existing.filter((e) => !e.deleted_at);
  const toAdd: SegmentPayload[] = [], skipped: QuranSegmentRange[] = [];
  for (const p of parts) {
    if (live.some((e) => overlaps(e, p))) skipped.push(p);
    else toAdd.push({ surah: p.surah, ayah_from: p.ayah_from, ayah_to: p.ayah_to, page: p.page, halves: p.halves, rating10: i.rating * 10, memorized_on: i.today, is_new: i.isNew });
  }
  return { ok: true, toAdd, skipped };
}

/** number of ayat of each surah (index = surah - 1), from the position rows */
export function surahLengths(rows: ReadonlyArray<QuranRow>): number[] {
  const out: number[] = [];
  for (const r of rows) out[r[0] - 1] = Math.max(out[r[0] - 1] ?? 0, r[1]);
  return out;
}

// ---- list ----
export interface ListSegment { id: string; surah: number; ayah_from: number; ayah_to: number; page: number; halves: number; rating10: number; is_new?: boolean; deleted_at?: string | null }
export interface SurahGroup<T extends ListSegment = ListSegment> { surah: number; segments: T[] }
/** Live segments grouped by surah (ascending), each group ordered by page then first ayah. */
export function groupBySurah<T extends ListSegment>(segments: T[]): SurahGroup<T>[] {
  const m = new Map<number, T[]>();
  for (const s of segments) if (!s.deleted_at) m.set(s.surah, [...(m.get(s.surah) ?? []), s]);
  return [...m.entries()].sort((a, b) => a[0] - b[0]).map(([surah, segs]) => ({ surah, segments: [...segs].sort((a, b) => a.page - b.page || a.ayah_from - b.ayah_from) }));
}
/** rating shown as a whole 0..10 number: half up of rating10 / 10 */
export const ratingOf = (rating10: number): number => halfUp(rating10, 10);
