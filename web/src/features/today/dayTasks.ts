// Member 3 (round I, 3-c) — the «اليوم» / «غداً» lists (contracts/today_v2.md §4 and §6). Pure.
// Order is the tasks page's own (rule K); in «اليوم» the dated tasks come first, then the undated ones.
import type { Idea } from '@/shared/types/entities';
import { doneTasks, isOpenTask, sortOpenTasks } from '../ideas/tasks';
import { dueDateOf, isDoneOn } from './taskDay';

export interface DayTasks { today: Idea[]; tomorrow: Idea[]; doneToday: Idea[] }

/** The calendar day after 'YYYY-MM-DD'. Pure date arithmetic in UTC, so no time zone or DST can shift it. */
function nextDay(dateISO: string): string {
  const [y, m, d] = dateISO.split('-').map(Number);
  return new Date(Date.UTC(y, m - 1, d + 1)).toISOString().slice(0, 10);
}

export function dayTasks(tasks: readonly Idea[], todayISO: string): DayTasks {
  const tomorrowISO = nextDay(todayISO);
  const due: Idea[] = [];
  const undated: Idea[] = [];
  const tomorrow: Idea[] = [];

  for (const t of tasks) {
    if (!isOpenTask(t)) continue;
    const date = dueDateOf(t);
    if (date === null) undated.push(t);
    else if (date <= todayISO) due.push(t);
    else if (date === tomorrowISO) tomorrow.push(t);
  }

  return {
    today: [...sortOpenTasks(due, todayISO), ...sortOpenTasks(undated, todayISO)],
    tomorrow: sortOpenTasks(tomorrow, todayISO),
    doneToday: doneTasks(tasks.filter((t) => isDoneOn(t, todayISO))),
  };
}
