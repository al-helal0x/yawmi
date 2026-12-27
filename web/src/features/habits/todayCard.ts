// Member 3 (round M) — what the routine card on «اليوم» shows.
import type { StepList, StepLog } from '@/shared/types/entities';
import { routineDay, stepItems } from './stepLogic';

export interface CardRow { id: string; title: string; done: number; total: number; current: string | null }

/** The lists due on that day, in the given order, each with its counter and the title of its current step. */
export const dueRows = (lists: readonly StepList[], logs: readonly StepLog[], todayISO: string): CardRow[] =>
  lists.flatMap((list) => {
    const day = routineDay(list, logs, todayISO, null);
    if (!day.due) return [];
    const current = stepItems(list).find((x) => x.id === day.current)?.title ?? null;
    return [{ id: list.id, title: list.title, done: day.done, total: day.total, current }];
  });
