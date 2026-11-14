// Member 3 — pure trip maths (unit-tested in tripStats.test.ts)
import type { Trip } from '@/shared/types/entities';

/** Actual duration in minutes: stored duration_min, else ended_at − started_at, else null (still running). */
export function tripMinutes(t: Pick<Trip, 'duration_min' | 'started_at' | 'ended_at'>): number | null {
  if (t.duration_min != null) return t.duration_min;
  if (!t.ended_at) return null;
  const m = Math.round((new Date(t.ended_at).getTime() - new Date(t.started_at).getTime()) / 60000);
  return Number.isFinite(m) && m >= 0 ? m : null;
}

export interface RouteStat { fromId: string | null; toId: string | null; count: number; avgMin: number; totalMin: number }

/** Average duration per (from → to) route; trips without a known duration are skipped. */
export function routeStats(trips: Trip[]): RouteStat[] {
  const map = new Map<string, RouteStat>();
  for (const t of trips) {
    if (t.deleted_at) continue;
    const m = tripMinutes(t);
    if (m == null) continue;
    const key = `${t.from_place_id ?? ''}>${t.to_place_id ?? ''}`;
    const cur = map.get(key) ?? { fromId: t.from_place_id, toId: t.to_place_id, count: 0, avgMin: 0, totalMin: 0 };
    cur.count += 1; cur.totalMin += m; cur.avgMin = Math.round(cur.totalMin / cur.count);
    map.set(key, cur);
  }
  return [...map.values()].sort((a, b) => b.count - a.count || b.totalMin - a.totalMin);
}
