import { describe, expect, it } from 'vitest';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { canMark, logWrite, monthRange, tapValue, weekDays, weekLabel, weekStartOfSettings } from './week';

const base = { user_id: 'u', created_at: '', updated_at: '2026-12-01T00:00:00Z', deleted_at: null };
const habit = (o: Partial<Habit> = {}) => ({ ...base, id: 'h', measure: 'check', target: 1, start_date: '2026-12-22', ...o }) as Habit;
const log = (o: Partial<HabitLog>): HabitLog => ({ ...base, id: 'l', habit_id: 'h', date: '2026-12-23', value: 1, ...o });

describe('current week', () => {
  it('starts on week_start_day, Saturday when unset', () => {
    const today = new Date(2026, 11, 27); // Sunday
    expect(weekDays(today, weekStartOfSettings(undefined)).map((d) => d.iso)[0]).toBe('2026-12-26');
    expect(weekDays(today, 7).map((d) => d.iso)[0]).toBe('2026-12-27');
    expect(weekDays(today, 1).map((d) => d.iso)).toEqual(['2026-12-21', '2026-12-22', '2026-12-23', '2026-12-24', '2026-12-25', '2026-12-26', '2026-12-27']);
  });
  it('labels one month or two', () => {
    expect(weekLabel(weekDays(new Date(2026, 11, 22), 7))).toBe('20 – 26 ديسمبر');
    expect(weekLabel(weekDays(new Date(2026, 11, 1), 7))).toBe('29 نوفمبر – 5 ديسمبر');
  });
  it('month range', () => { expect(monthRange(new Date(2027, 1, 10))).toEqual({ from: '2027-02-01', to: '2027-02-28' }); });
});

describe('marking', () => {
  it('only from the start date up to today', () => {
    expect(['2026-12-21', '2026-12-22', '2026-12-27', '2026-12-28'].map((d) => canMark(habit(), d, '2026-12-27'))).toEqual([false, true, true, false]);
  });
  it('check flips, count adds one', () => {
    expect([tapValue(habit(), 0), tapValue(habit(), 1)]).toEqual([1, 0]);
    expect(tapValue(habit({ measure: 'count', target: 8 }), 8)).toBe(9);
  });
  it('edits the governing row, creates one only when the day has none', () => {
    const logs = [log({ id: 'a' }), log({ id: 'b', updated_at: '2026-12-02T00:00:00Z' })];
    expect(logWrite('h', logs, '2026-12-23', 0)).toEqual({ id: 'b', habit_id: 'h', date: '2026-12-23', value: 0 });
    expect(logWrite('h', logs, '2026-12-24', 1)).toEqual({ habit_id: 'h', date: '2026-12-24', value: 1 });
  });
});
