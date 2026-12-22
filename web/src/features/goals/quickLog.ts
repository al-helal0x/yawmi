// Member 3 (phase 3b §9) — one-tap achievement on a goal card. Pure helpers, unit-tested in quickLog.test.ts.
import type { Activity, Goal } from '@/shared/types/entities';

export const QUICK_MINUTES = [5, 10, 15, 20, 30] as const;
export const MAX_QUICK_MIN = 1440;

/** custom-minutes field → whole minutes 1..1440, else null */
export function parseQuickMinutes(raw: string): number | null {
  const t = raw.trim().replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)));
  if (!/^\d+$/.test(t)) return null;
  const n = Number(t);
  return n >= 1 && n <= MAX_QUICK_MIN ? n : null;
}

/** The activity a quick log creates: started_at = now, done, domain = the goal's domain. Every column explicit (Demo applies no DB defaults). */
export function quickLogPayload(goal: Pick<Goal, 'id' | 'title' | 'domain'>, minutes: number, now: Date = new Date(), pages: number | null = null) {
  return {
    goal_id: goal.id, title: goal.title, domain: goal.domain, started_at: now.toISOString(),
    duration_min: minutes, status: 'done' as const, event_id: null, notes: null,
    // `pages` only when given: a goal counted in minutes writes exactly the old payload
    ...(pages != null && pages > 0 ? { pages } : {}),
  };
}

/** minutes done today (local calendar day of `now`), per goal id (or all goals when goalId is omitted) */
export function doneToday(activities: Activity[], now: Date, goalId?: string): number {
  const y = now.getFullYear(), m = now.getMonth(), d = now.getDate();
  let sum = 0;
  for (const a of activities) {
    if (a.deleted_at || a.status !== 'done' || !a.goal_id) continue;
    if (goalId && a.goal_id !== goalId) continue;
    const t = new Date(a.started_at);
    if (t.getFullYear() === y && t.getMonth() === m && t.getDate() === d) sum += a.duration_min;
  }
  return sum;
}

export const MAX_QUICK_PAGES = 100000;
/** optional pages field: empty → { ok, pages: null } (nothing recorded); a whole number 1..100000 → pages; 0 → nothing; anything else → not ok */
export function parseQuickPages(raw: string): { ok: boolean; pages: number | null } {
  const t = raw.trim().replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)));
  if (t === '') return { ok: true, pages: null };
  if (!/^\d+$/.test(t)) return { ok: false, pages: null };
  const n = Number(t);
  if (n > MAX_QUICK_PAGES) return { ok: false, pages: null };
  return { ok: true, pages: n === 0 ? null : n };
}
