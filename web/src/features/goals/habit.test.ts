import { describe, expect, it } from 'vitest';
import vec from '../../../../contracts/test_vectors/habit_counts.json';
import type { Activity, Goal } from '@/shared/types/entities';
import type { GoalDomain } from '@/shared/types/enums';
import { habitCount, habitFactor, habitItemOf, type HabitItem } from './habit';
import { habitStrings } from './strings.habit';
import { suggestForGap } from './suggest';

describe('habit_counts.json', () => {
  for (const c of vec.cases) it(c.name, () => { expect(habitCount(c.items as HabitItem[], c.now_minute)).toBe(c.count); });
});

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const goal = (id: string, domain: GoalDomain, target: number): Goal => ({ ...base, id, title: `هدف ${id}`, domain, weekly_target_min: target, unit: 'minutes', weekly_target_pages: 0, color: null, active: true });
const NOW = new Date(2026, 10, 18, 10, 0, 0); // Wed 18 Nov 2026, 10:00 local
const WEEK = '2026-11-14';
/** a done activity `daysAgo` days before NOW at hh:mm local, with a tiny duration so it does not change `remaining` much */
const act = (goal_id: string, daysAgo: number, hh: number, mm = 0, over: Partial<Activity> = {}): Activity => ({
  ...base, id: `a${Math.random()}`, goal_id, title: 't', domain: 'other', started_at: new Date(2026, 10, 18 - daysAgo, hh, mm).toISOString(),
  duration_min: 0, status: 'done', event_id: null, notes: null, pages: null, ...over,
});
const many = (g: string, n: number, hh: number) => Array.from({ length: n }, (_, k) => act(g, k + 1, hh));
const ids = (r: { goalId: string | null }[]) => r.map((x) => x.goalId);

describe('habit in suggestForGap', () => {
  const goals = [goal('a', 'other', 100), goal('b', 'other', 100)];

  it('without `now` the result is exactly the old one, whatever the history', () => {
    const acts = many('b', 6, 10);
    const old = suggestForGap({ gapMin: 60, goals, activities: acts, weekStartISO: WEEK });
    expect(old).toEqual(suggestForGap({ gapMin: 60, goals, activities: acts, weekStartISO: WEEK, now: undefined }));
    expect(old.every((s) => !s.reason.includes(habitStrings.habitReason))).toBe(true);
  });
  it('with `now` but no habit the result equals the old one', () => {
    const acts = [act('a', 1, 3), act('b', 40, 10)]; // far in time / too old
    expect(suggestForGap({ gapMin: 60, goals, activities: acts, weekStartISO: WEEK, now: NOW })).toEqual(suggestForGap({ gapMin: 60, goals, activities: acts, weekStartISO: WEEK }));
  });
  it('a morning habit wins in the morning, an evening habit wins in the evening', () => {
    // equal remaining; a is a morning goal (3 activities around 10:00), b an evening goal (3 around 21:00); `last` ties broken by habit only
    const acts = [...many('a', 3, 10), ...many('b', 3, 21)];
    const morning = suggestForGap({ gapMin: 60, goals, activities: acts, weekStartISO: WEEK, now: NOW });
    const evening = suggestForGap({ gapMin: 60, goals, activities: acts, weekStartISO: WEEK, now: new Date(2026, 10, 18, 21, 0) });
    expect(ids(morning)[0]).toBe('a');
    expect(ids(evening)[0]).toBe('b');
  });
  it('habit reason appears from count 2, not at count 1', () => {
    const one = suggestForGap({ gapMin: 60, goals: [goals[0]], activities: many('a', 1, 10), weekStartISO: WEEK, now: NOW })[0];
    const two = suggestForGap({ gapMin: 60, goals: [goals[0]], activities: many('a', 2, 10), weekStartISO: WEEK, now: NOW })[0];
    expect(one.reason).not.toContain(habitStrings.habitReason);
    expect(two.reason).toContain(habitStrings.habitReason);
  });
  it('the boost is capped at +50 % (count 5 equals count 9)', () => {
    expect(habitFactor(0)).toBe(1);
    expect(habitFactor(5)).toBe(1.5);
    expect(habitFactor(9)).toBe(habitFactor(5));
    // goal b is behind goal a by 40 % of base: 5 habits lift b to 1.5x, still below... a at base 1.0 vs b base 0.6*1.5 = 0.9 -> a first, even with 9 habits
    const gs = [goal('a', 'other', 100), goal('b', 'other', 100)];
    const acts = [act('b', 1, 12, 0, { duration_min: 40 }), ...many('b', 8, 10)];
    expect(ids(suggestForGap({ gapMin: 60, goals: gs, activities: acts, weekStartISO: WEEK, now: NOW }))[0]).toBe('a');
  });
  it('PREFERRED_BOOST (x1.5) is still applied after the habit factor', () => {
    // short gap prefers reading: a (reading, base 1) vs b (other, base 1 with max habit 1.5) -> a*1.5 = 1.5 vs 1.5: tie -> oldest activity first
    const gs = [goal('a', 'reading', 100), goal('b', 'other', 100)];
    const acts = many('b', 5, 10);
    const r = suggestForGap({ gapMin: 20, goals: gs, activities: acts, weekStartISO: WEEK, now: NOW });
    expect(ids(r)[0]).toBe('a'); // a never done (oldest) wins the tie
    const r2 = suggestForGap({ gapMin: 20, goals: [goal('a', 'reading', 100), goal('b', 'reading', 100)], activities: many('b', 5, 10), weekStartISO: WEEK, now: NOW });
    expect(ids(r2)[0]).toBe('b'); // same domain, habit lifts b above a
  });
  it('day and window edges: 28 days back counts, 29 does not; ±90 minutes inclusive', () => {
    const g = [goal('a', 'other', 100)];
    const n = (acts: Activity[]) => suggestForGap({ gapMin: 60, goals: g, activities: acts, weekStartISO: WEEK, now: NOW })[0].reason.includes(habitStrings.habitReason);
    expect(n([act('a', 28, 10), act('a', 27, 10)])).toBe(true);
    expect(n([act('a', 29, 10), act('a', 27, 10)])).toBe(false);
    expect(n([act('a', 1, 8, 30), act('a', 2, 11, 30)])).toBe(true);
    expect(n([act('a', 1, 8, 29), act('a', 2, 11, 31)])).toBe(false);
  });
  it('planned, deleted and future activities do not count', () => {
    const g = [goal('a', 'other', 100)];
    const acts = [act('a', 1, 10, 0, { status: 'planned' }), act('a', 2, 10, 0, { deleted_at: '2026-11-17T00:00:00Z' }), act('a', -1, 10)];
    expect(suggestForGap({ gapMin: 60, goals: g, activities: acts, weekStartISO: WEEK, now: NOW })[0].reason).not.toContain(habitStrings.habitReason);
  });
  it('days_ago and start_minute are local', () => {
    expect(habitItemOf(new Date(2026, 10, 17, 23, 30), 'done', false, NOW)).toEqual({ days_ago: 1, start_minute: 1410, status: 'done', deleted: false });
    expect(habitItemOf('not a date', 'done', false, NOW)).toBeNull();
  });
});
