// Member 3 (round M) — STUB (contracts/routine_insights.md §3-§5). Keep the signatures; test_vectors/round_m.json judges.
import type { Habit, HabitLog } from '@/shared/types/entities';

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

export function habitsYear(habits: readonly Habit[], logs: readonly HabitLog[], year: number, todayISO: string, weekStartIso: number): Year {
  void habits; void logs; void year; void todayISO; void weekStartIso;
  return { months: Array<number | null>(12).fill(null), best: null, span: null };
}

export function weekReview(habits: readonly Habit[], logs: readonly HabitLog[], todayISO: string, weekStartIso: number): Review {
  void habits; void logs; void weekStartIso;
  return { from: todayISO, to: todayISO, done: 0, expected: 0, pct: null, good: [], weak: null };
}

export function weekStats(activities: readonly StatActivity[], dateISO: string, weekStartIso: number): WeekStats {
  void activities; void weekStartIso;
  return { from: dateISO, total: 0, previous: 0, days: [0, 0, 0, 0, 0, 0, 0], groups: [], top_day: null };
}
