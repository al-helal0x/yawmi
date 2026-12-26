// OWNER: Member 2 — glue of §4 and §5 (contracts/today_v2.md): which rows each day shows, the free minutes, what the timer starts. Pure.
import { dayTasks, tasksOfDay } from '@/features/today';
import type { Idea } from '@/shared/types/entities';
import type { Gap, Suggestion } from '@/shared/types/engine';
import { gapRemaining } from './engine/buildDay';
import type { StartInput } from './timer/useTimer';

export interface DayRow { task: Idea; done: boolean; early: boolean }

/** today_v2.md §4: open tasks, then the done ones. Today's open list is `dayTasks().today`; the rest comes from `tasksOfDay`. */
export function dayRows(tasks: Idea[], dayISO: string, todayISO: string): DayRow[] {
  const day = tasksOfDay(tasks, dayISO, todayISO);
  const open = dayISO === todayISO ? dayTasks(tasks, todayISO).today : day.open;
  return [
    ...open.map((task) => ({ task, done: false, early: false })),
    ...day.done.map(({ task, early }) => ({ task, done: true, early })),
  ];
}

/** today_v2.md §1: the button is offered from 10 minutes. */
const MIN_ASK_MIN = 10;

/** Usable minutes left in the gap running now; null outside a gap or under the minimum. */
export function freeMinutes(gaps: Gap[], now: Date, marginPct: number): number | null {
  const t = now.getTime();
  const gap = gaps.find((g) => Date.parse(g.start) <= t && t < Date.parse(g.end));
  const rem = gap ? gapRemaining(gap, now, marginPct) : null;
  return rem && rem.usableMinutes >= MIN_ASK_MIN ? rem.usableMinutes : null;
}

/** The existing timer for a chosen task (no goal row) or goal suggestion. */
export function timerInput(option: { kind: 'task' | 'goal'; id?: string; title: string }, minutes: number, suggestions: Suggestion[]): StartInput {
  const s = option.kind === 'goal' ? suggestions.find((x) => (x.goalId ?? undefined) === option.id && (option.id !== undefined || x.title === option.title)) : undefined;
  return {
    mode: 'whole_gap', plannedMin: minutes,
    goal: { goalId: s?.goalId ?? null, title: option.title, domain: s?.domain ?? 'other' },
  };
}
