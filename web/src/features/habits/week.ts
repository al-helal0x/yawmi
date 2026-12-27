// Member 3 (round L) — pure helpers of the «عاداتي» list: the current week, its label, and what a tap writes.
import { isoDow, startOfWeek, toISODate } from '@/shared/lib/time';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { governingLogs } from './logic';
import { strings as s } from './strings';

export interface WeekDay { iso: string; dow: number; date: number; month: number }

/** user_settings.week_start_day, 6 (Saturday) when unset — the same default as the rest of the app. */
export const weekStartOfSettings = (day: number | undefined): number => (day && day >= 1 && day <= 7 ? day : 6);

export function weekDays(today: Date, weekStartIso: number): WeekDay[] {
  const first = startOfWeek(today, weekStartIso);
  return Array.from({ length: 7 }, (_, i) => {
    const d = new Date(first.getFullYear(), first.getMonth(), first.getDate() + i);
    return { iso: toISODate(d), dow: isoDow(d), date: d.getDate(), month: d.getMonth() };
  });
}

/** «20 – 26 ديسمبر», or «29 نوفمبر – 5 ديسمبر» across two months. */
export function weekLabel(days: readonly WeekDay[]): string {
  const a = days[0];
  const b = days[days.length - 1];
  const from = a.month === b.month ? `${a.date}` : `${a.date} ${s.months[a.month]}`;
  return `${from} – ${b.date} ${s.months[b.month]}`;
}

export const monthRange = (today: Date): { from: string; to: string } => ({
  from: toISODate(new Date(today.getFullYear(), today.getMonth(), 1)),
  to: toISODate(new Date(today.getFullYear(), today.getMonth() + 1, 0)),
});

/** A day can be marked from the start date up to today. */
export const canMark = (habit: Habit, dateISO: string, todayISO: string): boolean =>
  dateISO >= habit.start_date && dateISO <= todayISO;

/** The value after one tap: check flips 0/1, count adds one. (Minutes are typed, not tapped.) */
export const tapValue = (habit: Habit, current: number): number =>
  habit.measure === 'count' ? current + 1 : current >= habit.target ? 0 : 1;

/** The row to save: the governing row of that day is edited; a new one only when there is none. */
export function logWrite(habitId: string, logs: readonly HabitLog[], dateISO: string, value: number) {
  const row = governingLogs(habitId, logs).get(dateISO);
  return { ...(row ? { id: row.id } : {}), habit_id: habitId, date: dateISO, value };
}
