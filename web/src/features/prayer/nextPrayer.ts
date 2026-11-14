// OWNER: Member 2 — which prayer is next, and how long until it.
import type { PrayerDay } from '@/shared/types/entities';
import type { PrayerName } from '@/shared/types/enums';
import { addMinutes, hhmmOn } from '@/shared/lib/time';

/** Sunrise is not a prayer; it is shown separately. */
export const FIVE_PRAYERS: PrayerName[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

export interface NextPrayer { name: PrayerName; time: string; at: Date; minutesLeft: number; tomorrow: boolean }

/**
 * Next prayer after `now` for the day described by `day`.
 * When all five have passed, returns tomorrow's Fajr (approximated with today's time + 24h).
 */
export function nextPrayer(day: Pick<PrayerDay, 'date' | PrayerName>, now: Date): NextPrayer {
  for (const name of FIVE_PRAYERS) {
    const at = hhmmOn(day.date, day[name]);
    if (at.getTime() > now.getTime()) return { name, time: day[name], at, minutesLeft: Math.ceil((at.getTime() - now.getTime()) / 60000), tomorrow: false };
  }
  const at = addMinutes(hhmmOn(day.date, day.fajr), 24 * 60);
  return { name: 'fajr', time: day.fajr, at, minutesLeft: Math.ceil((at.getTime() - now.getTime()) / 60000), tomorrow: true };
}
