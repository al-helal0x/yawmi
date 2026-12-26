// Member 3 (round L) — STUB (contracts/habits.md §3, §5). Keep the signatures; test_vectors/habits.json judges.
import type { Habit, HabitLog } from '@/shared/types/entities';

export interface Tally { done: number; expected: number; pct: number | null }
export interface HabitDay { items: { id: string; done: boolean }[]; done: number; total: number; pct: number | null }
export interface HabitsTally extends Tally { top: { id: string; pct: number }[] }

export function habitDayProgress(habits: readonly Habit[], logs: readonly HabitLog[], dateISO: string, weekStartIso: number): HabitDay {
  void habits; void logs; void dateISO; void weekStartIso;
  return { items: [], done: 0, total: 0, pct: null };
}

export function habitPeriod(habit: Habit, logs: readonly HabitLog[], fromISO: string, toISO: string, todayISO: string, weekStartIso: number): Tally {
  void habit; void logs; void fromISO; void toISO; void todayISO; void weekStartIso;
  return { done: 0, expected: 0, pct: null };
}

export function habitsPeriod(habits: readonly Habit[], logs: readonly HabitLog[], fromISO: string, toISO: string, todayISO: string, weekStartIso: number): HabitsTally {
  void habits; void logs; void fromISO; void toISO; void todayISO; void weekStartIso;
  return { done: 0, expected: 0, pct: null, top: [] };
}

export function weekdayPattern(habit: Habit, logs: readonly HabitLog[], fromISO: string, toISO: string, todayISO: string, weekStartIso: number): Record<string, number | null> | null {
  void habit; void logs; void fromISO; void toISO; void todayISO; void weekStartIso;
  return null;
}
