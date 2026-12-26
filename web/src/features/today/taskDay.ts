// Member 3 (round I) — which day a task belongs to (contracts/today_v2.md §2 and §4). Pure.
import type { Idea } from '@/shared/types/entities';
import { localDateOf } from '../ideas/taskMoment';
import { isTask } from '../ideas/tasks';

/** 'YYYY-MM-DD' the task is due on: `remind_date`, else the local date of `remind_at`; null = no date. */
export function dueDateOf(t: Pick<Idea, 'remind_date' | 'remind_at'>): string | null {
  if (t.remind_date) return t.remind_date;
  return t.remind_at ? localDateOf(t.remind_at) || null : null;
}

/** There is no "completed at" column: a ticked task counts for the local date of its last update. */
export function isDoneOn(t: Pick<Idea, 'kind' | 'deleted_at' | 'status' | 'updated_at'>, dateISO: string): boolean {
  return isTask(t) && t.status === 'done' && localDateOf(t.updated_at) === dateISO;
}
