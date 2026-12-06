// Member 3 (phase 3b §8) — quick tasks = `ideas` rows with kind='task'. Pure helpers, unit-tested in tasks.test.ts.
// open = status 'active', ticked = 'done', urgent = priority 3, optional due date = remind_date ('YYYY-MM-DD').
import type { Idea } from '@/shared/types/entities';
import { newIdea, type IdeaPayload } from './hooks';

export const URGENT_PRIORITY = 3;

export const isTask = (i: Pick<Idea, 'kind' | 'deleted_at'>) => i.kind === 'task' && !i.deleted_at;
export const isUrgent = (i: Pick<Idea, 'priority'>) => i.priority >= URGENT_PRIORITY;
export type DueState = 'none' | 'overdue' | 'today' | 'later';

export function dueState(i: Pick<Idea, 'remind_date'>, todayISO: string): DueState {
  const d = i.remind_date;
  if (!d) return 'none';
  return d < todayISO ? 'overdue' : d === todayISO ? 'today' : 'later';
}

/** Payload for the title-only quick add: kind='task', status='active' (all other columns set explicitly — Demo applies no DB defaults). */
export function newTaskPayload(title: string): Omit<IdeaPayload, 'id'> | null {
  const t = title.trim();
  if (!t) return null;
  return { ...newIdea({ title: t, kind: 'task' }), status: 'active' };
}

/** Open tasks: urgent first, then due today / overdue (earliest date first), then the newest. */
export function sortOpenTasks(tasks: Idea[], todayISO: string): Idea[] {
  const rank = (i: Idea) => {
    const st = dueState(i, todayISO);
    return [isUrgent(i) ? 0 : 1, st === 'overdue' || st === 'today' ? 0 : 1] as const;
  };
  return [...tasks].sort((a, b) => {
    const [ua, da] = rank(a), [ub, db] = rank(b);
    return ua - ub || da - db
      || (da === 0 ? (a.remind_date ?? '').localeCompare(b.remind_date ?? '') : 0)
      || b.created_at.localeCompare(a.created_at);
  });
}

export function openTasks(ideas: Idea[], todayISO: string): Idea[] {
  return sortOpenTasks(ideas.filter((i) => isTask(i) && i.status === 'active'), todayISO);
}
/** Ticked tasks, most recently completed first. */
export function doneTasks(ideas: Idea[]): Idea[] {
  return ideas.filter((i) => isTask(i) && i.status === 'done').sort((a, b) => b.updated_at.localeCompare(a.updated_at));
}

/** ticking ⇄ un-ticking */
export const toggledStatus = (i: Pick<Idea, 'status'>): 'active' | 'done' => (i.status === 'done' ? 'active' : 'done');
export const toggledPriority = (i: Pick<Idea, 'priority'>): number => (isUrgent(i) ? 0 : URGENT_PRIORITY);
