// Member 3 (phase 4, round E) — weekly progress rows of a goal card (contracts/phase4_field.md §6). Pure.
import type { Goal } from '@/shared/types/entities';
import { usesMinutes, usesPages } from './pace';

export interface ProgressRow { kind: 'minutes' | 'pages'; done: number; target: number }

/**
 * `minutes` (or no unit, old goals): one row = the minutes bar, exactly as before (only when the target is > 0).
 * `pages`: one row for pages. `both`: two rows (minutes, then pages), each only when its target is > 0.
 */
export function progressRows(g: Pick<Goal, 'weekly_target_min' | 'unit' | 'weekly_target_pages'>, doneMin: number, donePages: number): ProgressRow[] {
  const rows: ProgressRow[] = [];
  if (usesMinutes(g) && g.weekly_target_min > 0) rows.push({ kind: 'minutes', done: doneMin, target: g.weekly_target_min });
  const tp = g.weekly_target_pages ?? 0;
  if (usesPages(g) && tp > 0) rows.push({ kind: 'pages', done: donePages, target: tp });
  return rows;
}
/** a goal is complete when it has at least one row and every row has reached its target */
export const isComplete = (rows: ProgressRow[]): boolean => rows.length > 0 && rows.every((r) => r.done >= r.target);
