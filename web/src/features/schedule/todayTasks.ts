// OWNER: Member 2 — pure logic of the «مهام اليوم» panel on the day view (contract §8). A task is an `ideas` row with kind='task'.
// Read/written through the data layer (useRows / useUpsertRow on 'ideas'); nothing is imported from the ideas feature.
import type { Idea } from '@/shared/types/entities';

export const URGENT_PRIORITY = 3;

/** 0 = urgent (priority 3), 1 = due today or overdue, 2 = any other open task. */
export type TaskTier = 0 | 1 | 2;

/** Rule K: open = kind 'task' and status 'inbox' or 'active' (done/archived and other kinds are excluded). */
export const isOpenTask = (i: Pick<Idea, 'kind' | 'status' | 'deleted_at'>): boolean => i.kind === 'task' && (i.status === 'inbox' || i.status === 'active') && !i.deleted_at;
/** Rule K: urgent = priority >= 3. */
export const isUrgent = (i: Pick<Idea, 'priority'>): boolean => i.priority >= URGENT_PRIORITY;
/** `remind_date` is the optional due date ('YYYY-MM-DD'; ISO dates compare lexicographically). */
export const isDueByToday = (i: Pick<Idea, 'remind_date'>, todayISO: string): boolean => !!i.remind_date && i.remind_date <= todayISO;
export const isOverdue = (i: Pick<Idea, 'remind_date'>, todayISO: string): boolean => !!i.remind_date && i.remind_date < todayISO;

export function taskTier(i: Pick<Idea, 'priority' | 'remind_date'>, todayISO: string): TaskTier {
  return isUrgent(i) ? 0 : isDueByToday(i, todayISO) ? 1 : 2;
}

/**
 * Open tasks for the day view: urgent first, then due today / overdue, then the other open tasks (so a task just added with a title only is visible at once).
 * Inside a group: newest `created_at` first (rule K, tasks.json).
 */
export function todayTasks(ideas: Idea[], todayISO: string, keepIds: ReadonlySet<string> = new Set()): Idea[] {
  // `keepIds` = tasks ticked in this session: they stay in the list (struck through) so the tick can be undone; they vanish on the next visit.
  return ideas
    .filter((i) => isOpenTask(i) || (keepIds.has(i.id) && i.kind === 'task' && !i.deleted_at))
    .map((i) => ({ i, tier: taskTier(i, todayISO) }))
    .sort((a, b) => a.tier - b.tier || b.i.created_at.localeCompare(a.i.created_at) || a.i.id.localeCompare(b.i.id))
    .map((x) => x.i);
}

/** Open tasks that are urgent or due today/overdue — the badge number. */
export const pressingCount = (ideas: Idea[], todayISO: string): number => ideas.filter((i) => isOpenTask(i) && taskTier(i, todayISO) < 2).length;

/** Columns of an `ideas` row that may be written back (never the generated `search`, `user_id` or timestamps). */
export const TASK_FIELDS = ['title', 'body', 'kind', 'status', 'priority', 'tags', 'source', 'remind_at', 'remind_prayer', 'remind_offset_min', 'remind_date', 'link_url', 'meta', 'pinned'] as const;

/** Quick add: the title only. kind='task', status='active' (open), source 'typed'. Returns null for an empty title. */
export function newTaskRow(title: string) {
  const t = title.trim();
  if (!t) return null;
  return {
    title: t, body: null, kind: 'task' as const, status: 'active' as const, priority: 0, tags: [] as string[], source: 'typed' as const,
    remind_at: null, remind_prayer: null, remind_offset_min: 0, remind_date: null, link_url: null, meta: {}, pinned: false,
  };
}

/** Ticking sets status='done'; un-ticking sets it back to 'active'. The COMPLETE row is returned (never a partial upsert). */
export function toggleTaskRow(i: Idea, done: boolean) {
  const out: Record<string, unknown> = { id: i.id };
  for (const k of TASK_FIELDS) out[k] = (i as unknown as Record<string, unknown>)[k] ?? null;
  return { ...out, status: done ? 'done' : 'active' } as { id: string; status: 'done' | 'active' } & Record<string, unknown>;
}

export type DueState = 'overdue' | 'today' | 'later' | 'none';
export const dueState = (i: Pick<Idea, 'remind_date'>, todayISO: string): DueState =>
  !i.remind_date ? 'none' : i.remind_date < todayISO ? 'overdue' : i.remind_date === todayISO ? 'today' : 'later';
