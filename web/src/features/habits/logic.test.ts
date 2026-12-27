// Member 3 (round L) — every case of test_vectors/habits.json, plus rules the vectors do not reach.
import { describe, expect, it } from 'vitest';
import vectors from '../../../../contracts/test_vectors/habits.json';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { habitDayProgress, habitPeriod, habitsPeriod, weekdayPattern } from './logic';

const base = { user_id: 'u', created_at: '2026-12-01T00:00:00Z', updated_at: '2026-12-01T00:00:00Z', deleted_at: null };
const habit = (o: Partial<Habit> = {}): Habit => ({
  ...base, id: 'h', title: 't', color: null, freq: 'daily', days_mask: 0, weekly_count: 0, time_mode: 'any', prayer: null,
  time_of_day: null, measure: 'check', target: 1, unit: null, goal_id: null, start_date: '2026-12-01', sort_order: 0, active: true, ...o,
});
const log = (o: Partial<HabitLog> = {}): HabitLog => ({ ...base, id: 'l', habit_id: 'h', date: '2026-12-10', value: 1, ...o });

const habits = vectors.habits.map(({ deleted, ...h }) => habit({ ...h, deleted_at: deleted ? base.updated_at : null }));
const logs = vectors.logs.map(({ deleted, ...l }) => log({ ...l, deleted_at: deleted ? l.updated_at : null }));

interface Args { date?: string; from?: string; to?: string; today?: string; week_start: number; habit_id?: string }

function run(fn: string, a: Args): unknown {
  const one = () => {
    const found = habits.find((h) => h.id === a.habit_id);
    if (!found) throw new Error(`unknown habit ${a.habit_id}`);
    return found;
  };
  switch (fn) {
    case 'day_progress': return habitDayProgress(habits, logs, a.date!, a.week_start);
    case 'habit_period': return habitPeriod(one(), logs, a.from!, a.to!, a.today!, a.week_start);
    case 'period': return habitsPeriod(habits, logs, a.from!, a.to!, a.today!, a.week_start);
    case 'weekday_pattern': return weekdayPattern(one(), logs, a.from!, a.to!, a.today!, a.week_start);
    default: throw new Error(`unknown fn ${fn}`);
  }
}

describe('habits vectors', () => {
  it.each(vectors.cases.map((c, i) => [i, c.fn, c] as const))('case %i: %s', (_i, fn, c) => {
    expect(run(fn, c.args)).toEqual(c.expect);
  });
});

describe('governing row', () => {
  const doneWith = (rows: HabitLog[]) => habitDayProgress([habit()], rows, '2026-12-10', 7).done;

  it('same updated_at: the larger id wins, in any order', () => {
    const rows = [log({ id: 'b', value: 0 }), log({ id: 'a', value: 1 })];
    expect(doneWith(rows)).toBe(0);
    expect(doneWith([...rows].reverse())).toBe(0);
  });
  it('compares updated_at as an instant, not as text', () => {
    const older = log({ id: 'z', value: 0, updated_at: '2026-12-10T12:00:00+03:00' });
    const newer = log({ id: 'a', value: 1, updated_at: '2026-12-10T10:00:00Z' });
    expect(doneWith([older, newer])).toBe(1);
  });
});
