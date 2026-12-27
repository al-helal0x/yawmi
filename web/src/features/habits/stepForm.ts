// Member 3 (round M) — pure helpers of the routine screens: the form, and what «تم» / «تخطَّ» / «تراجع» write.
import type { StepList, StepLog } from '@/shared/types/entities';
import { governingStepLogs, stepItems, type StepItem } from './stepLogic';
import { strings } from './strings';

const s = strings.routine;

export interface StepDraft { id: string; title: string; minutes: string }
export interface ListDraft { title: string; start: string; daysMask: number; steps: StepDraft[] }
export interface ListFields { title: string; start_time: string; days_mask: number; steps: { items: StepItem[] } }

/** The id is given once and survives editing the title or the order. */
export const newStep = (): StepDraft => ({ id: crypto.randomUUID(), title: '', minutes: '10' });

export const draftOf = (list?: StepList): ListDraft =>
  list
    ? {
      title: list.title,
      start: list.start_time.slice(0, 5),
      daysMask: list.days_mask,
      steps: stepItems(list).map((x) => ({ id: x.id, title: x.title, minutes: String(x.minutes) })),
    }
    : { title: '', start: '06:30', daysMask: 127, steps: [newStep()] };

export function fieldsOf(d: ListDraft): { fields: ListFields } | { error: string } {
  const title = d.title.trim();
  if (!title) return { error: s.errTitle };
  if (!/^\d{2}:\d{2}/.test(d.start)) return { error: s.errStart };
  if ((d.daysMask & 127) === 0) return { error: s.errDays };
  if (d.steps.length === 0) return { error: s.errNoSteps };
  const items = d.steps.map((x) => ({ id: x.id, title: x.title.trim(), minutes: Number(x.minutes) }));
  if (items.some((x) => !x.title)) return { error: s.errStepTitle };
  if (items.some((x) => !Number.isInteger(x.minutes) || x.minutes < 1 || x.minutes > 240)) return { error: s.errMinutes };
  return { fields: { title, start_time: d.start.slice(0, 5), days_mask: d.daysMask & 127, steps: { items } } };
}

/** Moves the step at `index` one place up (-1) or down (1). */
export function moveStep<T>(steps: readonly T[], index: number, by: -1 | 1): T[] {
  const to = index + by;
  const next = [...steps];
  if (to < 0 || to >= next.length) return next;
  [next[index], next[to]] = [next[to], next[index]];
  return next;
}

export const newListRow = (fields: ListFields, lists: readonly StepList[], todayISO: string) => ({
  ...fields,
  steps: { ...fields.steps },
  start_date: todayISO,
  sort_order: lists.reduce((max, l) => Math.max(max, l.sort_order), 0) + 1,
  active: true,
});

/** The row to save: the governing row of that step and day is edited; a new one only when there is none. */
export function stepLogWrite(listId: string, logs: readonly StepLog[], stepId: string, dateISO: string, state: 'done' | 'skipped' | 'none') {
  const row = governingStepLogs(listId, logs, dateISO).get(stepId);
  return { ...(row ? { id: row.id } : {}), list_id: listId, step_id: stepId, date: dateISO, state };
}
