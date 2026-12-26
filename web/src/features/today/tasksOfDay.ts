// Member 3 (round K) — the tasks of a chosen day (contracts/today_v2.md §4 and §6). Pure; judged by test_vectors/day_tasks.json.
import type { Idea } from '@/shared/types/entities';
import { localDateOf } from '../ideas/taskMoment';
import { isOpenTask, isTask, isUrgent } from '../ideas/tasks';
import { dueDateOf } from './taskDay';

export interface TasksOfDay { open: Idea[]; done: { task: Idea; early: boolean }[] }

const byId = (a: Idea, b: Idea) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0);
// The tasks page order for tasks of one day: urgent first, then newest first. Not sortOpenTasks: it reads remind_date only,
// so on «today» it would push a task dated by remind_at alone below the others.
const openOrder = (a: Idea, b: Idea) => Number(isUrgent(b)) - Number(isUrgent(a)) || b.created_at.localeCompare(a.created_at) || byId(a, b);
/** Most recently ticked first. */
const doneOrder = (a: Idea, b: Idea) => b.updated_at.localeCompare(a.updated_at) || byId(a, b);

export function tasksOfDay(tasks: readonly Idea[], dayISO: string, todayISO: string): TasksOfDay {
  if (dayISO < todayISO) return { open: [], done: [] };

  const open = tasks.filter((t) => isOpenTask(t) && dueDateOf(t) === dayISO).sort(openOrder);

  const done = tasks
    .filter((t) => {
      if (!isTask(t) || t.status !== 'done') return false;
      const due = dueDateOf(t);
      if (due === dayISO) return true;
      // «today» also shows what was ticked today from an earlier day or without a date
      return dayISO === todayISO && (due === null || due < todayISO) && localDateOf(t.updated_at) === todayISO;
    })
    .sort(doneOrder)
    // there is no "completed at" column: the tick day is the local date of the last update
    .map((task) => ({ task, early: dueDateOf(task) === dayISO && localDateOf(task.updated_at) < dayISO }));

  return { open, done };
}
