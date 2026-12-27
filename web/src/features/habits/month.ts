// Member 3 (round L) — pure helpers of the details page and the month board.
import { isoDow, toISODate } from '@/shared/lib/time';
import type { PrayerName } from '@/shared/types/enums';
import { PrayerNameLabelAr } from '@/shared/types/enums';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { governingLogs } from './logic';
import { strings as s } from './strings';
import type { WeekDay } from './week';

/** `month` is 0-based, as in Date. */
export interface Month { year: number; month: number }

export const monthOf = (d: Date): Month => ({ year: d.getFullYear(), month: d.getMonth() });
export const monthOfISO = (iso: string): Month => ({ year: Number(iso.slice(0, 4)), month: Number(iso.slice(5, 7)) - 1 });
export const addMonth = (m: Month, n: number): Month => monthOf(new Date(m.year, m.month + n, 1));
/** negative: a is earlier than b; 0: the same month. */
export const compareMonth = (a: Month, b: Month): number => (a.year - b.year) * 12 + (a.month - b.month);
/** «ديسمبر», with the year when it is not the current one. */
export const monthName = (m: Month, today: Date): string =>
  m.year === today.getFullYear() ? s.months[m.month] : `${s.months[m.month]} ${m.year}`;

export function monthDays(m: Month): WeekDay[] {
  const count = new Date(m.year, m.month + 1, 0).getDate();
  return Array.from({ length: count }, (_, i) => {
    const d = new Date(m.year, m.month, i + 1);
    return { iso: toISODate(d), dow: isoDow(d), date: i + 1, month: m.month };
  });
}

/** Empty cells before day 1 in a grid whose first column is week_start_day. */
export const leadingBlanks = (m: Month, weekStartIso: number): number =>
  (isoDow(new Date(m.year, m.month, 1)) - weekStartIso + 7) % 7;

/** The weeks of the month (by week_start_day, cut at the month's ends), without days after today. */
export function monthWeeks(m: Month, weekStartIso: number, todayISO: string): WeekDay[][] {
  const weeks: WeekDay[][] = [];
  for (const day of monthDays(m)) {
    if (day.iso > todayISO) break;
    if (weeks.length === 0 || day.dow === weekStartIso) weeks.push([]);
    weeks[weeks.length - 1].push(day);
  }
  return weeks;
}

/** Days of [fromISO, toISO] on which the habit reached its target (no weekly quota here). */
export function doneCount(habit: Habit, logs: readonly HabitLog[], fromISO: string, toISO: string): number {
  let n = 0;
  for (const [date, log] of governingLogs(habit.id, logs)) {
    if (date >= fromISO && date <= toISO && date >= habit.start_date && log.value >= habit.target) n++;
  }
  return n;
}

export function timeLabel(habit: Pick<Habit, 'time_mode' | 'prayer' | 'time_of_day'>): string {
  if (habit.time_mode === 'prayer' && habit.prayer) return s.afterPrayer(PrayerNameLabelAr[habit.prayer as PrayerName]);
  if (habit.time_mode === 'time' && habit.time_of_day) return habit.time_of_day.slice(0, 5);
  return s.timeMode.any;
}
