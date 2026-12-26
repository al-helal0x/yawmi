// Member 3 (round I, 3-b) — «أنجزت X من Y» (contracts/today_v2.md §2 and §6). Pure.
// `steps` = today's blocks without prayer and commute (the caller filters them).
import type { Idea } from '@/shared/types/entities';
import { isOpenTask } from '../ideas/tasks';
import { dueDateOf, isDoneOn } from './taskDay';

export interface DayProgress { done: number; total: number }

export function dayProgress(steps: readonly { status: string }[], tasks: readonly Idea[], todayISO: string): DayProgress {
  const stepsDone = steps.filter((s) => s.status === 'done').length;
  const tasksDone = tasks.filter((t) => isDoneOn(t, todayISO)).length;
  const tasksOpen = tasks.filter((t) => {
    const due = dueDateOf(t);
    return isOpenTask(t) && due !== null && due <= todayISO;
  }).length;
  return { done: stepsDone + tasksDone, total: steps.length + tasksOpen + tasksDone };
}
