import { describe, expect, it } from 'vitest';
import type { Habit } from '@/shared/types/entities';
import { draftOf, fieldsOf, newHabitRow, type Draft } from './form';
import { strings as s } from './strings';

const draft = (o: Partial<Draft> = {}): Draft => ({ ...draftOf(), title: ' ورد ', ...o });
const fields = (o: Partial<Draft> = {}) => {
  const r = fieldsOf(draft(o));
  if ('error' in r) throw new Error(r.error);
  return r.fields;
};

describe('habit form', () => {
  it('defaults: daily, any time, check with target 1', () => {
    expect(fields()).toMatchObject({ title: 'ورد', freq: 'daily', days_mask: 0, weekly_count: 0, time_mode: 'any', prayer: null, time_of_day: null, measure: 'check', target: 1, unit: null });
  });
  it('keeps only the columns of the chosen options', () => {
    expect(fields({ freq: 'days', daysMask: 5, weeklyCount: '4' })).toMatchObject({ days_mask: 5, weekly_count: 0 });
    expect(fields({ freq: 'weekly', daysMask: 5, weeklyCount: '4' })).toMatchObject({ days_mask: 0, weekly_count: 4 });
    expect(fields({ timeMode: 'prayer', prayer: 'asr', time: '07:00' })).toMatchObject({ prayer: 'asr', time_of_day: null });
    expect(fields({ measure: 'minutes', target: '15', unit: 'أكواب' })).toMatchObject({ target: 15, unit: null });
    expect(fields({ measure: 'check', target: '9' }).target).toBe(1);
  });
  it('reports what is missing', () => {
    const error = (o: Partial<Draft>) => (fieldsOf(draft(o)) as { error?: string }).error;
    expect(error({ title: '  ' })).toBe(s.errTitle);
    expect(error({ freq: 'days' })).toBe(s.errDays);
    expect(error({ freq: 'weekly', weeklyCount: '8' })).toBe(s.errWeekly);
    expect(error({ timeMode: 'time' })).toBe(s.errTime);
    expect(error({ measure: 'count', target: '0' })).toBe(s.errTarget);
    expect(error({ measure: 'count', target: '1.5' })).toBe(s.errTarget);
  });
  it('a new habit starts today, after the last one', () => {
    expect(newHabitRow(fields(), [{ sort_order: 4 } as Habit], '2026-12-27')).toMatchObject({ start_date: '2026-12-27', sort_order: 5, active: true, goal_id: null });
  });
});
