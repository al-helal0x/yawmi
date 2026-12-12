// OWNER: Member 2 — computeGaps per contracts/algorithms.md §2 (+ day-bounds helper).
import type { Gap, ResolvedBlock } from '@/shared/types/engine';
import type { PrayerDay, UserSettings } from '@/shared/types/entities';
import type { PrayerName } from '@/shared/types/enums';
import { addMinutes, diffMinutes, hhmmOn } from '@/shared/lib/time';
import { MIN_GAP_MIN } from '@/shared/constants/phase4';
import type { Span } from './types';

/**
 * Free gaps inside [dayStart, dayEnd]. Overlapping blocks are merged first; every block
 * (including `sleep` and `commute`) occupies time, so none of them ever becomes a gap.
 * Gaps shorter than `minGapMin` (raw minutes) are dropped.
 * `extraBusy` (rule M): trip margins. They occupy time like blocks (so they are never free) but are not blocks themselves.
 */
export function computeGaps(
  blocks: ResolvedBlock[],
  dayStart: Date,
  dayEnd: Date,
  safetyMarginPct: number,
  minGapMin = MIN_GAP_MIN,
  extraBusy: Span[] = [],
): Gap[] {
  const lo = dayStart.getTime();
  const hi = dayEnd.getTime();
  if (!(hi > lo)) return [];

  // clip to the window and sort
  const spans = [
    ...blocks.map((b) => [new Date(b.start).getTime(), new Date(b.end).getTime()] as [number, number]),
    ...extraBusy.map((b) => [b.start.getTime(), b.end.getTime()] as [number, number]),
  ]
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

const HHMM_STRICT = /^([01]?\d|2[0-3]):[0-5]\d$/;

type BoundsSettings = Pick<UserSettings, 'bedtime_after_isha_min'> & {
  target_bedtime?: string | null;
  /** Rule W (contract §4b): fixed wake target, used as the window start when `wake_prayer` is not set. */
  target_wake_time?: string | null;
  /** Rule S (contract §6): when set, the target is that day's prayer time + offset (offset may be negative). */
  bedtime_prayer?: PrayerName | null; bedtime_offset_min?: number;
  wake_prayer?: PrayerName | null; wake_offset_min?: number;
};

const prayerAt = (dateISO: string, prayer: PrayerDay | undefined, name: PrayerName | null | undefined, offset: number | undefined): Date | null => {
  const t = name ? prayer?.[name] : undefined;
  if (typeof t !== 'string' || !/^\d{1,2}:\d{2}/.test(t)) return null;
  const base = hhmmOn(dateISO, t.slice(0, 5).padStart(5, '0'));
  return Number.isNaN(base.getTime()) ? null : addMinutes(base, offset ?? 0);
};

/**
 * Day window (§2 + §6; Phase 3 rules S and W — contract §4b, vector day_rules.json).
 * dayStart = the anchored wake target (`wake_prayer` + offset) when set, else a valid `target_wake_time`, else Fajr (unchanged).
 * dayEnd = the anchored bedtime target (`bedtime_prayer` + offset) when set; otherwise `target_bedtime` on the day when its hour is >= 12,
 * else on the next day; with no (valid) target_bedtime it is Isha + bedtime_after_isha_min.
 * Missing prayer times: an anchored target falls back to the fixed rule; dayStart falls back to 05:00, dayEnd to 22:00 unless a bedtime is set.
 */
export function dayBounds(
  dateISO: string,
  prayer: PrayerDay | undefined,
  settings: BoundsSettings,
): { dayStart: Date; dayEnd: Date } {
  const hasPrayer = !!(prayer?.fajr && prayer?.isha);
  const fixedWake = settings.target_wake_time?.trim();
  const dayStart = prayerAt(dateISO, prayer, settings.wake_prayer, settings.wake_offset_min)
    ?? (fixedWake && HHMM_STRICT.test(fixedWake) ? hhmmOn(dateISO, fixedWake.padStart(5, '0')) : null)
    ?? (hasPrayer ? hhmmOn(dateISO, prayer!.fajr.slice(0, 5)) : hhmmOn(dateISO, FALLBACK_DAY_START));

  const anchoredEnd = prayerAt(dateISO, prayer, settings.bedtime_prayer, settings.bedtime_offset_min);
  if (anchoredEnd) return { dayStart, dayEnd: anchoredEnd };

  const bed = settings.target_bedtime?.trim();
  if (bed && HHMM_STRICT.test(bed)) {
    let dayEnd = hhmmOn(dateISO, bed.padStart(5, '0'));
    if (dayEnd.getHours() < 12) dayEnd = addMinutes(dayEnd, 24 * 60); // after midnight → next calendar day
    return { dayStart, dayEnd };
  }
  const dayEnd = hasPrayer
    ? addMinutes(hhmmOn(dateISO, prayer!.isha.slice(0, 5)), settings.bedtime_after_isha_min)
    : hhmmOn(dateISO, FALLBACK_DAY_END);
  return { dayStart, dayEnd };
}
