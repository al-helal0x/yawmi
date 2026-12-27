// Member 3 (round M) — the rows of the routine card on «اليوم».
import { describe, expect, it } from 'vitest';
import type { StepList, StepLog } from '@/shared/types/entities';
import { dueRows } from './todayCard';

const base = { user_id: 'u', created_at: '2026-12-01T00:00:00Z', updated_at: '2026-12-01T00:00:00Z', deleted_at: null };
const list: StepList = {
  ...base, id: 'm', title: 'r', start_time: '06:30', days_mask: 127, start_date: '2026-12-01', sort_order: 0, active: true,
  steps: { items: [{ id: 'a', title: 'x', minutes: 20 }, { id: 'b', title: 'y', minutes: 10 }] },
};
const log = (step_id: string, state: string): StepLog => ({ ...base, id: step_id, list_id: 'm', step_id, date: '2026-12-27', state });

describe('dueRows', () => {
  it('counts done steps and names the first unmarked one', () => {
    expect(dueRows([list], [log('a', 'done')], '2026-12-27')).toEqual([{ id: 'm', title: 'r', done: 1, total: 2, current: 'y' }]);
  });
  it('has no current step once all are done or skipped', () => {
    expect(dueRows([list], [log('a', 'done'), log('b', 'skipped')], '2026-12-27')[0]).toMatchObject({ done: 1, current: null });
  });
  it('leaves out a list that is not due', () => {
    expect(dueRows([list], [], '2026-11-30')).toEqual([]);
  });
});
