// Member 3 (round M) — STUB (contracts/routine_insights.md §2). Keep the signatures; test_vectors/round_m.json judges.
import type { StepList, StepLog } from '@/shared/types/entities';

export interface RoutineDay {
  due: boolean;
  steps: { id: string; at: string; state: 'done' | 'skipped' | 'none' }[];
  current: string | null;
  left_min: number | null;
  done: number;
  total: number;
  end: string;
}

/** `now`: 'HH:MM' on that date, or null. */
export function routineDay(list: StepList, logs: readonly StepLog[], dateISO: string, now: string | null): RoutineDay {
  void list; void logs; void dateISO; void now;
  return { due: false, steps: [], current: null, left_min: null, done: 0, total: 0, end: '00:00' };
}

export function routineWeek(list: StepList, logs: readonly StepLog[], todayISO: string, weekStartIso: number): { date: string; done: number; total: number }[] {
  void list; void logs; void todayISO; void weekStartIso;
  return [];
}
