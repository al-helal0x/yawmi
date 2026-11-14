import { describe, expect, it } from 'vitest';
import type { Trip } from '@/shared/types/entities';
import { routeStats, tripMinutes } from './tripStats';

const t = (over: Partial<Trip>): Trip => ({ id: Math.random().toString(), user_id: 'u', created_at: '', updated_at: '', deleted_at: null, from_place_id: 'home', to_place_id: 'uni', started_at: '2026-11-15T07:00:00Z', ended_at: null, duration_min: null, distance_m: null, source: 'manual', notes: null, ...over });

describe('tripMinutes', () => {
  it('prefers duration_min', () => { expect(tripMinutes(t({ duration_min: 40, ended_at: '2026-11-15T07:10:00Z' }))).toBe(40); });
  it('falls back to ended_at − started_at', () => { expect(tripMinutes(t({ ended_at: '2026-11-15T07:25:00Z' }))).toBe(25); });
  it('null while running', () => { expect(tripMinutes(t({}))).toBeNull(); });
  it('null for negative spans', () => { expect(tripMinutes(t({ ended_at: '2026-11-15T06:00:00Z' }))).toBeNull(); });
});

describe('routeStats', () => {
  it('averages per route, direction matters, skips deleted/unfinished', () => {
    const r = routeStats([
      t({ duration_min: 30 }), t({ duration_min: 40 }), t({ duration_min: 99, deleted_at: 'x' }), t({}),
      t({ from_place_id: 'uni', to_place_id: 'home', duration_min: 50 }),
    ]);
    expect(r).toHaveLength(2);
    expect(r[0]).toMatchObject({ fromId: 'home', toId: 'uni', count: 2, avgMin: 35 });
    expect(r[1]).toMatchObject({ fromId: 'uni', toId: 'home', count: 1, avgMin: 50 });
  });
  it('handles unknown endpoints as their own route', () => {
    expect(routeStats([t({ from_place_id: null, to_place_id: null, duration_min: 10 })])[0]).toMatchObject({ fromId: null, count: 1 });
  });
});
