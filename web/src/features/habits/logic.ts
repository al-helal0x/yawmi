// Member 3 (round L) — habit rules (contracts/habits.md §3, §5). Pure: no clock, no database.
// test_vectors/habits.json judges; tools/habits_reference.py is the reference.
import type { Habit, HabitLog } from '@/shared/types/entities';

export interface Tally { done: number; expected: number; pct: number | null }
export interface HabitDay { items: { id: string; done: boolean }[]; done: number; total: number; pct: number | null }
export interface HabitsTally extends Tally { top: { id: string; pct: number }[] }

// Dates are handled as whole day numbers since 1970-01-01, so no timezone or DST can shift them.
const DAY_MS = 86_400_000;
const dayNum = (iso: string): number => Date.parse(`${iso}T00:00:00Z`) / DAY_MS;
/** 1 = Monday … 7 = Sunday. Day 0 (1970-01-01) was a Thursday. */
const isoDow = (d: number): number => ((((d + 3) % 7) + 7) % 7) + 1;
const weekStartOf = (d: number, weekStartIso: number): number => d - ((isoDow(d) - weekStartIso + 7) % 7);

/** Half up, integers only. null when nothing is expected. */
const percent = (done: number, expected: number): number | null =>
  expected === 0 ? null : Math.floor((200 * done + expected) / (2 * expected));
/** round(num / den) half up, integers only. */
const halfUp = (num: number, den: number): number => Math.floor((2 * num + den) / (2 * den));

const isLive = (h: Habit): boolean => h.active && !h.deleted_at;
const compareText = (a: string, b: string): number => (a < b ? -1 : a > b ? 1 : 0);

/** The governing row of each day of one habit: the latest updated_at wins, then the larger id. */
export function governingLogs(habitId: string, logs: readonly HabitLog[]): Map<string, HabitLog> {
  const governing = new Map<string, HabitLog>();
  for (const log of logs) {
    if (log.habit_id !== habitId || log.deleted_at) continue;
    const current = governing.get(log.date);
    const newer = !current
      || (Date.parse(log.updated_at) - Date.parse(current.updated_at) || compareText(log.id, current.id)) > 0;
    if (newer) governing.set(log.date, log);
  }
  return governing;
}

/** Day numbers on which the habit reached its target. */
function doneDays(habit: Habit, logs: readonly HabitLog[]): Set<number> {
  const start = dayNum(habit.start_date);
  const done = new Set<number>();
  for (const [date, log] of governingLogs(habit.id, logs)) {
    const d = dayNum(date);
    if (log.value >= habit.target && d >= start) done.add(d);
  }
  return done;
}

function countDone(done: ReadonlySet<number>, from: number, to: number): number {
  let n = 0;
  for (let d = from; d <= to; d++) if (done.has(d)) n++;
  return n;
}

function isDue(habit: Habit, done: ReadonlySet<number>, d: number, weekStartIso: number): boolean {
  if (!isLive(habit) || d < dayNum(habit.start_date)) return false;
  if (habit.freq === 'daily') return true;
  if (habit.freq === 'days') return (habit.days_mask & (1 << (isoDow(d) - 1))) !== 0;
  return done.has(d) || countDone(done, weekStartOf(d, weekStartIso), d - 1) < habit.weekly_count;
}

export function habitDayProgress(habits: readonly Habit[], logs: readonly HabitLog[], dateISO: string, weekStartIso: number): HabitDay {
  const date = dayNum(dateISO);
  const items: HabitDay['items'] = [];
  for (const h of [...habits].sort((a, b) => a.sort_order - b.sort_order || compareText(a.id, b.id))) {
    const done = doneDays(h, logs);
    if (isDue(h, done, date, weekStartIso)) items.push({ id: h.id, done: done.has(date) });
  }
  const n = items.filter((i) => i.done).length;
  return { items, done: n, total: items.length, pct: percent(n, items.length) };
}

export function habitPeriod(habit: Habit, logs: readonly HabitLog[], fromISO: string, toISO: string, todayISO: string, weekStartIso: number): Tally {
  const nothing: Tally = { done: 0, expected: 0, pct: null };
  if (!isLive(habit)) return nothing;
  const today = dayNum(todayISO);
  const from = Math.max(dayNum(fromISO), dayNum(habit.start_date));
  const to = Math.min(dayNum(toISO), today);
  if (from > to) return nothing;

  const done = doneDays(habit, logs);
  let n = 0;
  let expected = 0;
  if (habit.freq !== 'weekly') {
    for (let d = from; d <= to; d++) {
      // An unfinished today stays out of the denominator.
      if (!isDue(habit, done, d, weekStartIso) || (d === today && !done.has(d))) continue;
      expected++;
      if (done.has(d)) n++;
    }
  } else {
    const quota = habit.weekly_count;
    for (let week = weekStartOf(from, weekStartIso); week <= to; week += 7) {
      const low = Math.max(week, from);
      const high = Math.min(week + 6, to);
      const count = countDone(done, low, high);
      if (week <= today && today <= week + 6) {
        // Current week: the share covers the days before today, and never drops below what is done.
        const got = Math.min(count, quota);
        n += got;
        expected += Math.max(halfUp(quota * (Math.min(today, high + 1) - low), 7), got);
      } else {
        const share = halfUp(quota * (high - low + 1), 7);
        n += Math.min(count, share);
        expected += share;
      }
    }
  }
  return { done: n, expected, pct: percent(n, expected) };
}

export function habitsPeriod(habits: readonly Habit[], logs: readonly HabitLog[], fromISO: string, toISO: string, todayISO: string, weekStartIso: number): HabitsTally {
  const rows = habits.map((habit) => ({ habit, tally: habitPeriod(habit, logs, fromISO, toISO, todayISO, weekStartIso) }));
  const done = rows.reduce((sum, r) => sum + r.tally.done, 0);
  const expected = rows.reduce((sum, r) => sum + r.tally.expected, 0);
  const top = rows
    .flatMap(({ habit, tally }) => (tally.pct === null ? [] : [{ habit, done: tally.done, pct: tally.pct }]))
    .sort((a, b) => b.pct - a.pct || b.done - a.done
      || a.habit.sort_order - b.habit.sort_order || compareText(a.habit.id, b.habit.id))
    .slice(0, 3)
    .map((r) => ({ id: r.habit.id, pct: r.pct }));
  return { done, expected, pct: percent(done, expected), top };
}

export function weekdayPattern(habit: Habit, logs: readonly HabitLog[], fromISO: string, toISO: string, todayISO: string, weekStartIso: number): Record<string, number | null> | null {
  if (habit.freq === 'weekly') return null;
  const done = doneDays(habit, logs);
  const today = dayNum(todayISO);
  const to = Math.min(dayNum(toISO), today);
  const counts = Array.from({ length: 7 }, () => ({ done: 0, expected: 0 }));
  for (let d = dayNum(fromISO); d <= to; d++) {
    if (!isDue(habit, done, d, weekStartIso) || (d === today && !done.has(d))) continue;
    const slot = counts[isoDow(d) - 1];
    slot.expected++;
    if (done.has(d)) slot.done++;
  }
  return Object.fromEntries(counts.map((c, i) => [String(i + 1), percent(c.done, c.expected)]));
}
