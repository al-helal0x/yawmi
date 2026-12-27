// Member 3 (round M) — routine steps (contracts/routine_insights.md §2). Pure: no clock, no database.
// test_vectors/round_m.json judges; tools/round_m_reference.py is the reference.
import type { StepList, StepLog } from '@/shared/types/entities';
import { dayISO, dayNum, isoDow, weekStartOf } from './days';

export interface RoutineDay {
  due: boolean;
  steps: { id: string; at: string; state: 'done' | 'skipped' | 'none' }[];
  current: string | null;
  left_min: number | null;
  done: number;
  total: number;
  end: string;
}

export interface StepItem { id: string; title: string; minutes: number }
type State = RoutineDay['steps'][number]['state'];

const minutesOf = (hhmm: string): number => Number(hhmm.slice(0, 2)) * 60 + Number(hhmm.slice(3, 5));
const two = (n: number): string => String(n).padStart(2, '0');
/** Wraps past midnight. */
const clock = (min: number): string => `${two(Math.floor((min % 1440) / 60))}:${two(min % 60)}`;

/** The governing row of each step of one list on one day: the latest updated_at wins, then the larger id. */
export function governingStepLogs(listId: string, logs: readonly StepLog[], dateISO: string): Map<string, StepLog> {
  const governing = new Map<string, StepLog>();
  for (const log of logs) {
    if (log.list_id !== listId || log.date !== dateISO || log.deleted_at) continue;
    const current = governing.get(log.step_id);
    const newer = !current
      || (Date.parse(log.updated_at) - Date.parse(current.updated_at) || (log.id > current.id ? 1 : -1)) > 0;
    if (newer) governing.set(log.step_id, log);
  }
  return governing;
}

/** `steps` is jsonb `{items: [{id, title, minutes}]}`, in order. */
export function stepItems(list: Pick<StepList, 'steps'>): StepItem[] {
  const items = (list.steps as { items?: unknown }).items;
  return Array.isArray(items) ? (items as StepItem[]) : [];
}

const isDue = (list: StepList, d: number): boolean =>
  list.active && !list.deleted_at && d >= dayNum(list.start_date) && (list.days_mask & (1 << (isoDow(d) - 1))) !== 0;

/** `now`: 'HH:MM' on that date, or null. */
export function routineDay(list: StepList, logs: readonly StepLog[], dateISO: string, now: string | null): RoutineDay {
  const rows = governingStepLogs(list.id, logs, dateISO);
  const steps: RoutineDay['steps'] = [];
  let at = minutesOf(list.start_time);
  let current: string | null = null;
  let left: number | null = null;
  for (const item of stepItems(list)) {
    const state = (rows.get(item.id)?.state ?? 'none') as State;
    steps.push({ id: item.id, at: clock(at), state });
    if (state === 'none' && current === null) {
      current = item.id;
      if (now !== null) {
        const n = minutesOf(now);
        if (n >= at && n < at + item.minutes) left = at + item.minutes - n;
      }
    }
    at += item.minutes;
  }
  return {
    due: isDue(list, dayNum(dateISO)),
    steps,
    current,
    left_min: left,
    done: steps.filter((x) => x.state === 'done').length,
    total: steps.length,
    end: clock(at),
  };
}

export function routineWeek(list: StepList, logs: readonly StepLog[], todayISO: string, weekStartIso: number): { date: string; done: number; total: number }[] {
  const today = dayNum(todayISO);
  const out: { date: string; done: number; total: number }[] = [];
  for (let d = weekStartOf(today, weekStartIso); d <= today; d++) {
    if (!isDue(list, d)) continue;
    const date = dayISO(d);
    const { done, total } = routineDay(list, logs, date, null);
    out.push({ date, done, total });
  }
  return out;
}
