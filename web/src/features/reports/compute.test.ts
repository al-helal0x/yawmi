import { describe, expect, it } from 'vitest';
import type { Activity, Goal, JournalEntry, SleepLog, Trip } from '@/shared/types/entities';
import { addDaysISO, computeWeeklyReport, delta, goalsProgress, hasAnyData, type ReportData } from './compute';

const base = { user_id: 'u', created_at: '2026-11-16T09:00:00', updated_at: '', deleted_at: null };
const empty: ReportData = { goals: [], activities: [], sleep: [], journal: [], ideas: [], trips: [], events: [] };
const W = '2026-11-14';
const act = (o: Partial<Activity>): Activity => ({ ...base, id: Math.random().toString(), goal_id: null, title: 't', domain: 'other', started_at: new Date('2026-11-15T10:00:00').toISOString(), duration_min: 30, status: 'done', event_id: null, notes: null, ...o });

describe('computeWeeklyReport', () => {
  it('has the contract shape for an empty week', () => {
    const r = computeWeeklyReport(empty, W);
    expect(r).toMatchObject({ week_start: '2026-11-14', week_end: '2026-11-20', commute_min: 0, invested_min: 0, activities_count: 0, ideas_captured: 0, avg_sleep_min: 0, goals: [] });
    expect(r.daily).toHaveLength(7);
    expect(r.daily[0]).toEqual({ date: '2026-11-14', invested_min: 0, sleep_min: 0, mood: null, energy: null });
    expect(Object.keys(r.by_domain).sort()).toEqual(['course', 'other', 'quran', 'reading', 'skill', 'study']);
    expect(hasAnyData(r)).toBe(false);
  });
  it('sums only done activities inside the week, by domain / goal / day', () => {
    const g: Goal = { ...base, id: 'g1', title: 'قراءة', domain: 'reading', weekly_target_min: 100, color: null, active: true };
    const r = computeWeeklyReport({ ...empty, goals: [g], activities: [
      act({ goal_id: 'g1', domain: 'reading', duration_min: 40 }),
      act({ goal_id: 'g1', domain: 'reading', duration_min: 20, started_at: new Date('2026-11-16T08:00:00').toISOString() }),
      act({ status: 'planned' }), act({ deleted_at: 'x' }),
      act({ started_at: new Date('2026-11-21T08:00:00').toISOString() }), // next week
    ] }, W);
    expect(r.invested_min).toBe(60); expect(r.activities_count).toBe(2);
    expect(r.by_domain.reading).toBe(60); expect(r.goals[0]).toMatchObject({ goal_id: 'g1', target_min: 100, done_min: 60 });
    expect(r.daily[1].invested_min).toBe(40); expect(r.daily[2].invested_min).toBe(20);
  });
  it('sleep is attributed to the wake-up day and averaged over days with data', () => {
    const l = (s: string, e: string): SleepLog => ({ ...base, id: s, sleep_start: new Date(s).toISOString(), sleep_end: new Date(e).toISOString(), source: 'manual', quality: null, notes: null });
    const r = computeWeeklyReport({ ...empty, sleep: [l('2026-11-14T23:00:00', '2026-11-15T07:00:00'), l('2026-11-15T23:00:00', '2026-11-16T05:00:00')] }, W);
    expect(r.daily[1].sleep_min).toBe(480); expect(r.daily[2].sleep_min).toBe(360); expect(r.avg_sleep_min).toBe(420);
  });
  it('mood/energy come from the journal; commute from trips else commute events', () => {
    const j: JournalEntry = { ...base, id: 'j', entry_date: '2026-11-15', body: '', mood: 4, energy: 2, audio_path: null };
    const trip: Trip = { ...base, id: 't', from_place_id: null, to_place_id: null, started_at: new Date('2026-11-15T07:00:00').toISOString(), ended_at: null, duration_min: 35, distance_m: null, source: 'manual', notes: null };
    const r = computeWeeklyReport({ ...empty, journal: [j], trips: [trip] }, W);
    expect(r.daily[1]).toMatchObject({ mood: 4, energy: 2 }); expect(r.commute_min).toBe(35);
    const ev = { ...base, id: 'e', title: 'x', kind: 'commute' as const, starts_at: new Date('2026-11-15T07:00:00').toISOString(), ends_at: new Date('2026-11-15T07:50:00').toISOString(), status: 'planned' as const, place_id: null, routine_id: null, notes: null, is_exception: false };
    expect(computeWeeklyReport({ ...empty, events: [ev] }, W).commute_min).toBe(50);
  });
  it('addDaysISO crosses months', () => { expect(addDaysISO('2026-11-28', 7)).toBe('2026-12-05'); expect(addDaysISO('2026-11-14', -7)).toBe('2026-11-07'); });
  it('goalsProgress caps each goal at its target and ignores no-target goals', () => {
    expect(goalsProgress([
      { goal_id: 'a', title: '', domain: 'other', target_min: 100, done_min: 150 }, { goal_id: 'b', title: '', domain: 'other', target_min: 100, done_min: 50 }, { goal_id: 'c', title: '', domain: 'other', target_min: 0, done_min: 30 },
    ])).toEqual({ done: 150, target: 200, pct: 75 });
    expect(goalsProgress([]).pct).toBe(0);
  });
  it('delta', () => { expect(delta(150, 100)).toEqual({ diff: 50, pct: 50 }); expect(delta(10, 0)).toEqual({ diff: 10, pct: null }); });
});
