// Member 3 (round M) — year, review and week stats (contracts/routine_insights.md §3-§5). Pure: no clock, no database.
// test_vectors/round_m.json judges; tools/round_m_reference.py is the reference.
import type { Habit, HabitLog } from '@/shared/types/entities';
import { dayISO, dayNum, weekStartOf } from './days';
import { habitPeriod, habitsPeriod } from './logic';

export interface Year { months: (number | null)[]; best: number | null; span: [number, number] | null }
export interface ReviewRow { id: string; done: number; expected: number; pct: number }
export interface Review {
  from: string; to: string; done: number; expected: number; pct: number | null;
  good: ReviewRow[]; weak: (ReviewRow & { lower_to: number | null }) | null;
}
/** `local_date` is the device-local date of `started_at`. */
export interface StatActivity { local_date: string; duration_min: number; domain: string; goal_id: string | null; status: string; deleted: boolean }
export interface StatGroup { key: string; minutes: number }
export interface WeekStats {
  from: string; total: number; previous: number; days: number[]; groups: StatGroup[];
  top_day: { date: string; minutes: number; group: StatGroup } | null;
}

const compareText = (a: string, b: string): number => (a < b ? -1 : a > b ? 1 : 0);

export function habitsYear(habits: readonly Habit[], logs: readonly HabitLog[], year: number, todayISO: string, weekStartIso: number): Year {
  const months = Array.from({ length: 12 }, (_, m) => {
    const from = `${year}-${String(m + 1).padStart(2, '0')}-01`;
    // Day 0 of the next month is the last day of this one.
    const to = new Date(Date.UTC(year, m + 1, 0)).toISOString().slice(0, 10);
    return habitsPeriod(habits, logs, from, to, todayISO, weekStartIso).pct;
  });
  let best: number | null = null;
  let top = -1;
  const rated: number[] = [];
  months.forEach((pct, i) => {
    if (pct === null) return;
    rated.push(i + 1);
    // `>=`: a tie goes to the later month.
    if (pct >= top) { top = pct; best = i + 1; }
  });
  return { months, best, span: rated.length > 1 ? [rated[0], rated[rated.length - 1]] : null };
}

/** The most times a week the habit asks for now. */
const perWeek = (h: Habit): number => {
  if (h.freq === 'weekly') return h.weekly_count;
  if (h.freq === 'daily') return 7;
  return [0, 1, 2, 3, 4, 5, 6].filter((i) => (h.days_mask & (1 << i)) !== 0).length;
};

export function weekReview(habits: readonly Habit[], logs: readonly HabitLog[], todayISO: string, weekStartIso: number): Review {
  const today = dayNum(todayISO);
  let first = weekStartOf(today, weekStartIso);
  // The current week only on its last day, otherwise the previous one.
  if (today !== first + 6) first -= 7;
  const from = dayISO(first);
  const to = dayISO(first + 6);
  const { done, expected, pct } = habitsPeriod(habits, logs, from, to, todayISO, weekStartIso);

  const rows = habits.flatMap((habit) => {
    const t = habitPeriod(habit, logs, from, to, todayISO, weekStartIso);
    return t.pct === null ? [] : [{ habit, row: { id: habit.id, done: t.done, expected: t.expected, pct: t.pct } }];
  });
  const byOrder = (a: Habit, b: Habit): number => a.sort_order - b.sort_order || compareText(a.id, b.id);

  const good = rows
    .filter((r) => r.row.pct >= 80)
    .sort((a, b) => b.row.pct - a.row.pct || b.row.done - a.row.done || byOrder(a.habit, b.habit))
    .slice(0, 2)
    .map((r) => r.row);

  const low = rows
    .filter((r) => r.row.pct < 60)
    .sort((a, b) => a.row.pct - b.row.pct || byOrder(a.habit, b.habit))[0];
  let weak: Review['weak'] = null;
  if (low) {
    const n = Math.max(1, low.row.done - 1);
    weak = { ...low.row, lower_to: n < perWeek(low.habit) ? n : null };
  }
  return { from, to, done, expected, pct, good, weak };
}

const sumMinutes = (rows: readonly StatActivity[]): number => rows.reduce((sum, a) => sum + a.duration_min, 0);

/** Minutes per field (the goal when there is one, else the domain), largest first, then by key. */
function groupsOf(rows: readonly StatActivity[]): StatGroup[] {
  const minutes = new Map<string, number>();
  for (const a of rows) {
    const key = a.goal_id ? `goal:${a.goal_id}` : `domain:${a.domain}`;
    minutes.set(key, (minutes.get(key) ?? 0) + a.duration_min);
  }
  return [...minutes]
    .map(([key, m]) => ({ key, minutes: m }))
    .filter((g) => g.minutes > 0)
    .sort((a, b) => b.minutes - a.minutes || compareText(a.key, b.key));
}

export function weekStats(activities: readonly StatActivity[], dateISO: string, weekStartIso: number): WeekStats {
  const first = weekStartOf(dayNum(dateISO), weekStartIso);
  const weekFrom = (start: number): StatActivity[] => activities.filter((a) => {
    if (a.deleted || a.status !== 'done') return false;
    const d = dayNum(a.local_date);
    return d >= start && d <= start + 6;
  });
  const current = weekFrom(first);
  const onDay = (d: number): StatActivity[] => current.filter((a) => dayNum(a.local_date) === d);
  const days = Array.from({ length: 7 }, (_, i) => sumMinutes(onDay(first + i)));

  const most = Math.max(...days);
  let top_day: WeekStats['top_day'] = null;
  if (most > 0) {
    // indexOf: a tie goes to the earlier day.
    const d = first + days.indexOf(most);
    top_day = { date: dayISO(d), minutes: most, group: groupsOf(onDay(d))[0] };
  }
  return {
    from: dayISO(first),
    total: sumMinutes(current),
    previous: sumMinutes(weekFrom(first - 7)),
    days,
    groups: groupsOf(current),
    top_day,
  };
}
