import { describe, expect, it } from 'vitest';
import type { Trip } from '@/shared/types/entities';
import { prefillDuration, routeStats, tripMinutes } from './tripStats';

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

describe('prefillDuration — Rule P', () => {
  const A = 'a', B = 'b';
  const tr = (m: number, day: number, from = A, to = B) => t({ id: `t${day}-${m}`, from_place_id: from, to_place_id: to, started_at: new Date(2026, 10, day, 8).toISOString(), duration_min: m });
  const routine = (over: object = {}) => ({ kind: 'commute' as const, active: true, from_place_id: A, to_place_id: B, duration_min: 30, start_mode: 'fixed' as const, start_time: '07:00', end_mode: 'fixed' as const, end_time: '07:30', sort_order: 1, ...over });
  it('nothing known → null', () => { expect(prefillDuration(A, B, [], [])).toBeNull(); expect(prefillDuration(null, B, [routine()], [])).toBeNull(); });
  it('routine only → its duration', () => expect(prefillDuration(A, B, [routine({ duration_min: 25 })], [])).toBe(25));
  it('routine seeds the average while there is room: (30+40)/2=35', () => expect(prefillDuration(A, B, [routine()], [tr(40, 1)])).toBe(35));
  it('round half up: (30+35)/2=32.5 → 33', () => expect(prefillDuration(A, B, [routine()], [tr(35, 1)])).toBe(33));
  it('8 trips fill the window → routine no longer counts', () => {
    const ts = [60, 60, 60, 60, 60, 60, 60, 60].map((m, i) => tr(m, i + 1));
    expect(prefillDuration(A, B, [routine()], ts)).toBe(60);
  });
  it('7 trips + routine seed = 8 values', () => {
    const ts = [40, 40, 40, 40, 40, 40, 40].map((m, i) => tr(m, i + 1));
    expect(prefillDuration(A, B, [routine({ duration_min: 30 })], ts)).toBe(39);   // (30+280)/8 = 38.75
  });
  it('only the last 8 trips count (oldest dropped)', () => {
    const ts = [100, 10, 10, 10, 10, 10, 10, 10, 10].map((m, i) => tr(m, i + 1));
    expect(prefillDuration(A, B, [], ts)).toBe(10);
  });
  it('other pair / inactive / non-commute routines are ignored; duration derived from fixed times', () => {
    expect(prefillDuration(A, B, [routine({ active: false }), routine({ kind: 'course' }), routine({ from_place_id: B, to_place_id: A })], [tr(20, 1, B, A)])).toBeNull();
    expect(prefillDuration(A, B, [routine({ duration_min: null, end_time: '07:45' })], [])).toBe(45);
  });
});
