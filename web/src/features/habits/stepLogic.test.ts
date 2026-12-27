// Member 3 (round M) — the routine cases of test_vectors/round_m.json, plus rules the vectors do not reach.
import { describe, expect, it } from 'vitest';
import vectors from '../../../../contracts/test_vectors/round_m.json';
import type { StepList, StepLog } from '@/shared/types/entities';
import { routineDay, routineWeek } from './stepLogic';

const base = { user_id: 'u', created_at: '2026-12-01T00:00:00Z', updated_at: '2026-12-01T00:00:00Z', deleted_at: null };
const lists: StepList[] = vectors.step_lists.map(({ deleted, ...l }) => ({
  ...base, title: 't', sort_order: 0, ...l, deleted_at: deleted ? base.updated_at : null,
}));
const logs: StepLog[] = vectors.step_logs.map(({ deleted, ...l }) => ({ ...base, ...l, deleted_at: deleted ? l.updated_at : null }));

interface Args { list_id?: string; date?: string; now?: string | null; today?: string; week_start?: number }

const listOf = (id: string | undefined): StepList => {
  const found = lists.find((l) => l.id === id);
  if (!found) throw new Error(`unknown list ${id}`);
  return found;
};

const cases = vectors.cases.filter((c) => c.fn.startsWith('routine_'));

describe('round M vectors: routine', () => {
  it.each(cases.map((c, i) => [i, c.fn, c] as const))('case %i: %s', (_i, fn, c) => {
    const a = c.args as Args;
    const got = fn === 'routine_day'
      ? routineDay(listOf(a.list_id), logs, a.date!, a.now ?? null)
      : routineWeek(listOf(a.list_id), logs, a.today!, a.week_start!);
    expect(got).toEqual(c.expect);
  });
});

describe('routine rules', () => {
  const row = (o: Partial<StepLog>): StepLog => ({ ...base, id: 'a', list_id: 'm', step_id: 'fajr', date: '2026-12-27', state: 'done', ...o });
  const first = (rows: StepLog[]) => routineDay(listOf('m'), rows, '2026-12-27', null).steps[0].state;

  it('same updated_at: the larger id wins, in any order', () => {
    const rows = [row({ id: 'b', state: 'skipped' }), row({ id: 'a' })];
    expect(first(rows)).toBe('skipped');
    expect(first([...rows].reverse())).toBe('skipped');
  });
  it('a deleted row is ignored', () => {
    expect(first([row({ deleted_at: base.updated_at })])).toBe('none');
  });
  it('an inactive or deleted list is not due', () => {
    expect(routineDay({ ...listOf('m'), active: false }, [], '2026-12-27', null).due).toBe(false);
    expect(routineDay({ ...listOf('m'), deleted_at: base.updated_at }, [], '2026-12-27', null).due).toBe(false);
  });
});
