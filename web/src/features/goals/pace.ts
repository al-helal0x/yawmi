// Member 3 (phase 4, round E) — reading pace for goals in pages (contracts/phase4_field.md §6). Pure; judged by contracts/test_vectors/pages_pace.json.
import type { Activity } from '@/shared/types/entities';
import { habitItemOf } from './habit';

/** One activity of a goal. `status`/`deleted`/`days_ago` are optional: when present they filter (done, not deleted, 0..28 days); the vector omits them. */
export interface PaceItem { minutes: number; pages: number; status?: string; deleted?: boolean; days_ago?: number }

export const PACE_DAYS = 28;
export const PACE_MIN_MINUTES = 30;

/** Tenths of a page per hour: floor((2*600*P + M) / (2*M)) from M total minutes and P total pages of the activities that have both values > 0; null when M < 30 or P = 0. */
export function paceTenths(acts: PaceItem[]): number | null {
  let m = 0, p = 0;
  for (const a of acts) {
    if (a.status !== undefined && a.status !== 'done') continue;
    if (a.deleted) continue;
    if (a.days_ago !== undefined && (a.days_ago < 0 || a.days_ago > PACE_DAYS)) continue;
    if (!(a.minutes > 0) || !(a.pages > 0)) continue;
    m += a.minutes; p += a.pages;
  }
  if (m < PACE_MIN_MINUTES || p === 0) return null;
  return Math.floor((2 * 600 * p + m) / (2 * m));
}

/** Whole pages that fit in `gapMin` minutes at `tenths` tenths-of-a-page per hour: floor(gap * tenths / 600). */
export function pagesForGap(gapMin: number, tenths: number): number {
  return Math.floor((gapMin * tenths) / 600);
}

/** Pace of one goal from its activities (done, not deleted, last 28 local days, with minutes and pages), relative to `now`. */
export function goalPaceTenths(goalId: string, activities: Activity[], now: Date): number | null {
  const items: PaceItem[] = [];
  for (const a of activities) {
    if (a.goal_id !== goalId || !a.pages) continue;
    const h = habitItemOf(a.started_at, a.status, !!a.deleted_at, now);
    if (!h) continue;
    items.push({ minutes: a.duration_min, pages: a.pages, status: h.status, deleted: h.deleted, days_ago: h.days_ago });
  }
  return paceTenths(items);
}

export const usesPages = (g: { unit?: string }) => g.unit === 'pages' || g.unit === 'both';
export const usesMinutes = (g: { unit?: string }) => !g.unit || g.unit === 'minutes' || g.unit === 'both';
