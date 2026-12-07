// Member 3 (phase 3b §8) — quick tasks = `ideas` rows with kind='task'. Pure helpers, unit-tested in tasks.test.ts.
// Rule K (contracts/test_vectors/tasks.json): open = status 'inbox' or 'active', ticked = 'done', urgent = priority >= 3, optional due date = remind_date ('YYYY-MM-DD').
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

/** Rule K order: urgent, then due today / overdue (remind_date <= today), then the rest; inside every group the newest created_at first. */
export function sortOpenTasks(tasks: Idea[], todayISO: string): Idea[] {
  const group = (i: Idea) => (isUrgent(i) ? 0 : (i.remind_date ?? '9999') <= todayISO && i.remind_date ? 1 : 2);
  return [...tasks].sort((a, b) => group(a) - group(b) || b.created_at.localeCompare(a.created_at));
}

export const isOpenTask = (i: Pick<Idea, 'kind' | 'deleted_at' | 'status'>) => isTask(i) && (i.status === 'inbox' || i.status === 'active');
export function openTasks(ideas: Idea[], todayISO: string): Idea[] {
  return sortOpenTasks(ideas.filter(isOpenTask), todayISO);
}
/** Ticked tasks, most recently completed first. */
export function doneTasks(ideas: Idea[]): Idea[] {
  return ideas.filter((i) => isTask(i) && i.status === 'done').sort((a, b) => b.updated_at.localeCompare(a.updated_at));
}

/** ticking ⇄ un-ticking */
export const toggledStatus = (i: Pick<Idea, 'status'>): 'active' | 'done' => (i.status === 'done' ? 'active' : 'done');
export const toggledPriority = (i: Pick<Idea, 'priority'>): number => (isUrgent(i) ? 0 : URGENT_PRIORITY);
