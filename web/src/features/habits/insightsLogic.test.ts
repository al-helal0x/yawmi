// Member 3 (round M) — the year, review and week stats cases of test_vectors/round_m.json.
import { describe, expect, it } from 'vitest';
import vectors from '../../../../contracts/test_vectors/round_m.json';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { habitsYear, weekReview, weekStats } from './insightsLogic';

const base = { user_id: 'u', created_at: '2026-10-01T00:00:00Z', updated_at: '2026-10-01T00:00:00Z', deleted_at: null };
const habits: Habit[] = vectors.habits.map(({ deleted, ...h }) => ({
  ...base, title: 't', color: null, time_mode: 'any', prayer: null, time_of_day: null, measure: 'check', unit: null, goal_id: null,
  ...h, deleted_at: deleted ? base.updated_at : null,
}));
const logs: HabitLog[] = vectors.habit_logs.map(({ deleted, ...l }) => ({ ...base, ...l, deleted_at: deleted ? l.updated_at : null }));

interface Args { year?: number; today?: string; date?: string; week_start: number }

function run(fn: string, a: Args): unknown {
  switch (fn) {
    case 'year': return habitsYear(habits, logs, a.year!, a.today!, a.week_start);
    case 'review': return weekReview(habits, logs, a.today!, a.week_start);
    case 'week_stats': return weekStats(vectors.activities, a.date!, a.week_start);
    default: throw new Error(`unknown fn ${fn}`);
  }
}

// Every case that is not a routine one (those are in stepLogic.test.ts), so a new fn cannot be skipped silently.
const cases = vectors.cases.filter((c) => !c.fn.startsWith('routine_'));

describe('round M vectors: insights', () => {
  it.each(cases.map((c, i) => [i, c.fn, c] as const))('case %i: %s', (_i, fn, c) => {
    expect(run(fn, c.args as Args)).toEqual(c.expect);
  });
});
