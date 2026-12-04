// OWNER: Member 2 — prayer-anchored events (contracts/algorithms.md §5). Pure.
import type { PrayerDay } from '@/shared/types/entities';
import type { PrayerName } from '@/shared/types/enums';
import { addMinutes, hhmmOn } from '@/shared/lib/time';

/**
 * start = prayer time on `dateISO` + offset; end = start + duration (the stored duration is kept).
 * Returns null when that day's prayer time is unavailable (callers then keep the stored times).
 */
export function anchoredTimes(
  dateISO: string,
  prayer: Pick<PrayerDay, PrayerName> | undefined,
  anchor: PrayerName | null | undefined,
  offsetMin: number | undefined,
  durationMin: number,
): { start: Date; end: Date } | null {
  const t = anchor ? prayer?.[anchor] : undefined;
  if (!anchor || typeof t !== 'string' || !/^\d{1,2}:\d{2}/.test(t)) return null;
  const base = hhmmOn(dateISO, t.slice(0, 5).padStart(5, '0'));
  if (Number.isNaN(base.getTime())) return null;
  const start = addMinutes(base, offsetMin ?? 0);
  return { start, end: addMinutes(start, durationMin) };
}

/** Whole minutes between two ISO timestamps (the event's stored duration). */
export const storedDurationMin = (startsAt: string, endsAt: string): number =>
  Math.round((new Date(endsAt).getTime() - new Date(startsAt).getTime()) / 60000);
