// OWNER: Member 2 — which day the tasks card shows (contracts/today_v2.md §4). Pure.
import { addDaysISO, isValidISODate } from './dates';

export type DayKey = 'today' | 'tomorrow' | 'other';

/** `picked` = null follows today. A picked day that is now in the past falls back to today. */
export const selectedDay = (picked: string | null, todayISO: string): string =>
  picked !== null && picked > todayISO ? picked : todayISO;

export function dayKey(dayISO: string, todayISO: string): DayKey {
  if (dayISO === todayISO) return 'today';
  return dayISO === addDaysISO(todayISO, 1) ? 'tomorrow' : 'other';
}

/** The new `picked` for a chosen day; an empty, invalid or past value leaves it as it was. */
export function pickDay(picked: string | null, value: string, todayISO: string): string | null {
  if (!isValidISODate(value) || value < todayISO) return picked;
  return value === todayISO ? null : value;
}
