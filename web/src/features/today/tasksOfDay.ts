// Member 3 (round K) — STUB (contracts/today_v2.md §4, §6): same signature, incomplete rules.
// Missing: ordering, the extra «today» ticks, `early`, days before today. Judged by test_vectors/day_tasks.json.
import type { Idea } from '@/shared/types/entities';
import { isOpenTask, isTask } from '../ideas/tasks';
import { dueDateOf } from './taskDay';

export interface TasksOfDay { open: Idea[]; done: { task: Idea; early: boolean }[] }

export function tasksOfDay(tasks: readonly Idea[], dayISO: string, todayISO: string): TasksOfDay {
  void todayISO;
  const onDay = tasks.filter((t) => isTask(t) && !t.deleted_at && dueDateOf(t) === dayISO);
  return {
    open: onDay.filter((t) => isOpenTask(t)),
    done: onDay.filter((t) => t.status === 'done').map((task) => ({ task, early: false })),
  };
}
