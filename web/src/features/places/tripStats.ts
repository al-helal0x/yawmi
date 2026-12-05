// Member 3 — pure trip maths (unit-tested in tripStats.test.ts)
import type { Routine, Trip } from '@/shared/types/entities';
import { LEARN_WINDOW } from '@/shared/constants/phase3';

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

const hm = (v: string | null | undefined) => { const x = /^(\d{1,2}):(\d{2})/.exec(v ?? ''); return x ? Number(x[1]) * 60 + Number(x[2]) : null; };

/** Planned duration of a commute routine: duration_min, else fixed end − fixed start; null when it cannot be known. */
export function routineDurationMin(r: Pick<Routine, 'duration_min' | 'start_mode' | 'start_time' | 'end_mode' | 'end_time'>): number | null {
  if (r.duration_min != null && r.duration_min > 0) return r.duration_min;
  if (r.start_mode === 'fixed' && r.end_mode === 'fixed') {
    const a = hm(r.start_time), b = hm(r.end_time);
    if (a != null && b != null && b > a) return b - a;
  }
  return null;
}

type RouteRoutine = Pick<Routine, 'kind' | 'active' | 'from_place_id' | 'to_place_id' | 'duration_min' | 'start_mode' | 'start_time' | 'end_mode' | 'end_time' | 'sort_order'> & { deleted_at?: string | null };

/**
 * Rule P (contracts/phase3_routines.md): prefill for a new trip A → B.
 * values = [duration of the matching commute routine, only while the window has room] + durations of the last LEARN_WINDOW trips
 * of the same (from → to) pair, oldest first. prefill = floor((2S+n)/(2n)) (round half up). null = nothing to prefill.
 */
export function prefillDuration(fromId: string | null, toId: string | null, routines: RouteRoutine[], trips: Trip[]): number | null {
  if (!fromId || !toId) return null;
  const hist = trips
    .filter((t) => !t.deleted_at && t.from_place_id === fromId && t.to_place_id === toId)
    .map((t) => ({ at: t.started_at, m: tripMinutes(t) }))
    .filter((x): x is { at: string; m: number } => x.m != null && x.m > 0)
    .sort((a, b) => a.at.localeCompare(b.at))
    .map((x) => x.m);
  const recent = hist.slice(-LEARN_WINDOW);
  const routine = routines
    .filter((r) => !r.deleted_at && r.active && r.kind === 'commute' && r.from_place_id === fromId && r.to_place_id === toId)
    .sort((a, b) => a.sort_order - b.sort_order)
    .map(routineDurationMin).find((m) => m != null) ?? null;
  const vals = recent.length < LEARN_WINDOW && routine != null ? [routine, ...recent] : recent;
  if (!vals.length) return null;
  const n = vals.length, S = vals.reduce((a, b) => a + b, 0);
  return Math.floor((2 * S + n) / (2 * n));
}
