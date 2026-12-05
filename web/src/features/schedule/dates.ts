// OWNER: Member 2 — ISO-date helpers ('YYYY-MM-DD', device-local calendar days).
import { hhmmOn, isoDow, startOfWeek, toISODate } from '@/shared/lib/time';

const noon = (iso: string) => hhmmOn(iso, '12:00'); // noon avoids DST edge cases when adding days

export function isValidISODate(s: string | null | undefined): s is string {
  return !!s && /^\d{4}-\d{2}-\d{2}$/.test(s) && toISODate(noon(s)) === s;
}
export function addDaysISO(iso: string, n: number): string {
  const d = noon(iso);
  d.setDate(d.getDate() + n);
  return toISODate(d);
}
/** First day of the week containing `iso`, given week_start_day (ISO: 1=Mon … 7=Sun). */
export const weekStartISOFor = (iso: string, weekStartDay: number): string => toISODate(startOfWeek(noon(iso), weekStartDay));
export const weekDates = (startISO: string): string[] => Array.from({ length: 7 }, (_, i) => addDaysISO(startISO, i));
/** The first date on or after `fromISO` that falls on ISO weekday `dow` (1=Mon … 7=Sun). Used to show "planned / average" for a weekday tab. */
export function nextDateForWeekday(fromISO: string, dow: number): string {
  const diff = (dow - isoDow(noon(fromISO)) + 7) % 7;
  return addDaysISO(fromISO, diff);
}
