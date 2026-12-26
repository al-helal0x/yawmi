// Member 3 (phase 4, round J) — what the surah cards draw: the strength bar, the juz and how long ago. Display only:
// the bands come from surahDetail (the same ones «تفاصيل السورة» shows), nothing is recomputed here.
import { QURAN_ROWS } from '@/shared/quran/data';
import type { QuranSegmentRow } from '@/shared/types/entities';
import { positionOf } from '../ranges/ranges';
import type { Band } from './strength';
import type { SegmentDetail } from './surahDetail';

/** worst first, so the part that needs attention starts the bar */
const ORDER: Band[] = ['weak', 'due', 'solid'];

/** one part per band that is present, sized by the half pages in it */
export function barParts(segments: { band: Band; row: Pick<QuranSegmentRow, 'halves'> }[]): { band: Band; halves: number }[] {
  return ORDER.map((band) => ({ band, halves: segments.filter((s) => s.band === band).reduce((n, s) => n + s.row.halves, 0) })).filter((p) => p.halves > 0);
}

/** first and last juz touched by the memorized segments; null when no position is known */
export function juzSpan(segments: Pick<SegmentDetail, 'row'>[]): [number, number] | null {
  const all: number[] = [];
  for (const { row } of segments) {
    for (const ayah of [row.ayah_from, row.ayah_to]) {
      const juz = positionOf(QURAN_ROWS, row.surah, ayah)?.juz;
      if (juz !== undefined) all.push(juz);
    }
  }
  return all.length ? [Math.min(...all), Math.max(...all)] : null;
}

/** whole days from one 'YYYY-MM-DD' to another (calendar days, no time zone involved) */
export function daysBetween(fromISO: string, toISO: string): number {
  const day = (iso: string) => { const [y, m, d] = iso.split('-').map(Number); return Date.UTC(y, m - 1, d) / 86_400_000; };
  return day(toISO) - day(fromISO);
}
