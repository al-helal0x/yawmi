// Member 3 (round M) — the routine form and what marking a step writes.
import { describe, expect, it } from 'vitest';
import type { StepList, StepLog } from '@/shared/types/entities';
import { draftOf, fieldsOf, moveStep, newListRow, stepLogWrite, type ListDraft } from './stepForm';
import { strings } from './strings';

const s = strings.routine;
const base = { user_id: 'u', created_at: '2026-12-01T00:00:00Z', updated_at: '2026-12-01T00:00:00Z', deleted_at: null };
const list: StepList = {
  ...base, id: 'm', title: 't', start_time: '06:30:00', days_mask: 95, start_date: '2026-12-01', sort_order: 3, active: true,
  steps: { items: [{ id: 'a', title: 'x', minutes: 20 }, { id: 'b', title: 'y', minutes: 10 }] },
};
const draft = (o: Partial<ListDraft> = {}): ListDraft => ({ ...draftOf(list), ...o });

describe('routine form', () => {
  it('editing keeps step ids through a new title and a new order', () => {
    const d = draft();
    d.steps = moveStep([{ ...d.steps[0], title: 'z' }, d.steps[1]], 0, 1);
    const got = fieldsOf(d);
    expect('fields' in got && got.fields.steps.items).toEqual([{ id: 'b', title: 'y', minutes: 10 }, { id: 'a', title: 'z', minutes: 20 }]);
    expect('fields' in got && got.fields.start_time).toBe('06:30');
  });
  it('moving past an end changes nothing', () => {
    expect(moveStep([1, 2], 0, -1)).toEqual([1, 2]);
    expect(moveStep([1, 2], 1, 1)).toEqual([1, 2]);
  });
  it.each([
    [draft({ title: ' ' }), s.errTitle],
    [draft({ start: '' }), s.errStart],
    [draft({ daysMask: 0 }), s.errDays],
    [draft({ steps: [] }), s.errNoSteps],
    [draft({ steps: [{ id: 'a', title: '', minutes: '5' }] }), s.errStepTitle],
    [draft({ steps: [{ id: 'a', title: 'x', minutes: '0' }] }), s.errMinutes],
    [draft({ steps: [{ id: 'a', title: 'x', minutes: '241' }] }), s.errMinutes],
    [draft({ steps: [{ id: 'a', title: 'x', minutes: '1.5' }] }), s.errMinutes],
  ])('rejects %#', (d, error) => {
    expect(fieldsOf(d)).toEqual({ error });
  });
  it('a new list goes last and starts today', () => {
    const got = fieldsOf(draft());
    if (!('fields' in got)) throw new Error(got.error);
    expect(newListRow(got.fields, [list], '2026-12-27')).toMatchObject({ sort_order: 4, start_date: '2026-12-27', active: true });
  });
});

describe('step write', () => {
  const log = (o: Partial<StepLog>): StepLog => ({ ...base, id: 'l', list_id: 'm', step_id: 'a', date: '2026-12-27', state: 'done', ...o });

  it('creates a row when there is none', () => {
    expect(stepLogWrite('m', [], 'a', '2026-12-27', 'done')).toEqual({ list_id: 'm', step_id: 'a', date: '2026-12-27', state: 'done' });
  });
  it('undo writes none on the governing row', () => {
    const rows = [log({ id: 'old' }), log({ id: 'new', updated_at: '2026-12-27T00:00:00Z' })];
    expect(stepLogWrite('m', rows, 'a', '2026-12-27', 'none')).toMatchObject({ id: 'new', state: 'none' });
  });
});
