// OWNER: Member 2 — computeGaps per contracts/algorithms.md §2 (+ day-bounds helper).
import type { Gap, ResolvedBlock } from '@/shared/types/engine';
import type { PrayerDay, UserSettings } from '@/shared/types/entities';
import { addMinutes, diffMinutes, hhmmOn } from '@/shared/lib/time';

/**
 * Free gaps inside [dayStart, dayEnd]. Overlapping blocks are merged first; every block
 * (including `sleep` and `commute`) occupies time, so none of them ever becomes a gap.
 * Gaps shorter than `minGapMin` (raw minutes) are dropped.
 */
export function computeGaps(
  blocks: ResolvedBlock[],
  dayStart: Date,
  dayEnd: Date,
  safetyMarginPct: number,
  minGapMin = 15,
): Gap[] {
  const lo = dayStart.getTime();
  const hi = dayEnd.getTime();
  if (!(hi > lo)) return [];

  // clip to the window and sort
  const spans = blocks
    .map((b) => [new Date(b.start).getTime(), new Date(b.end).getTime()] as [number, number])
    .filter(([s, e]) => Number.isFinite(s) && Number.isFinite(e) && e > s && e > lo && s < hi)
    .map(([s, e]) => [Math.max(s, lo), Math.min(e, hi)] as [number, number])
    .sort((a, b) => a[0] - b[0]);

  // merge overlaps (touching spans merge too)
  const merged: [number, number][] = [];
  for (const sp of spans) {
    const last = merged[merged.length - 1];
    if (last && sp[0] <= last[1]) last[1] = Math.max(last[1], sp[1]);
    else merged.push([sp[0], sp[1]]);
  }

  const gaps: Gap[] = [];
  const push = (s: number, e: number) => {
    const minutes = diffMinutes(new Date(s), new Date(e));
    if (minutes < minGapMin) return;
    gaps.push({
      start: new Date(s).toISOString(),
      end: new Date(e).toISOString(),
      minutes,
      usableMinutes: Math.floor((minutes * (100 - safetyMarginPct)) / 100),
    });
  };

  let cursor = lo;
  for (const [s, e] of merged) {
    if (s > cursor) push(cursor, s);
    cursor = Math.max(cursor, e);
  }
  if (cursor < hi) push(cursor, hi);
  return gaps;
}

/** Fallback window when prayer times are unavailable (documented in DELIVERY_NOTES.md). */
export const FALLBACK_DAY_START = '05:00';
export const FALLBACK_DAY_END = '22:00';

/**
 * Default day window: dayStart = Fajr, dayEnd = Isha + bedtime_after_isha_min.
 * Falls back to FALLBACK_DAY_START/END when prayer times are missing.
 */
export function dayBounds(dateISO: string, prayer: PrayerDay | undefined, settings: Pick<UserSettings, 'bedtime_after_isha_min'>): { dayStart: Date; dayEnd: Date } {
  if (prayer?.fajr && prayer?.isha) {
    return {
      dayStart: hhmmOn(dateISO, prayer.fajr.slice(0, 5)),
      dayEnd: addMinutes(hhmmOn(dateISO, prayer.isha.slice(0, 5)), settings.bedtime_after_isha_min),
    };
  }
  return { dayStart: hhmmOn(dateISO, FALLBACK_DAY_START), dayEnd: hhmmOn(dateISO, FALLBACK_DAY_END) };
}
