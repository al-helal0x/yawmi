import { describe, expect, it } from 'vitest';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { addMonth, compareMonth, doneCount, leadingBlanks, monthDays, monthWeeks, timeLabel } from './month';

const dec = { year: 2026, month: 11 };

describe('month helpers', () => {
  it('moves across years', () => {
    expect(addMonth(dec, 1)).toEqual({ year: 2027, month: 0 });
    expect(addMonth({ year: 2027, month: 0 }, -1)).toEqual(dec);
    expect(compareMonth(dec, { year: 2027, month: 0 })).toBe(-1);
  });
  it('lays the grid out from week_start_day (1 December 2026 is a Tuesday)', () => {
    expect(monthDays(dec)).toHaveLength(31);
    expect([leadingBlanks(dec, 7), leadingBlanks(dec, 6), leadingBlanks(dec, 2)]).toEqual([2, 3, 0]);
  });
  it('splits into weeks and stops at today', () => {
    const spans = (ws: number, today: string) => monthWeeks(dec, ws, today).map((w) => [w[0].date, w[w.length - 1].date]);
    expect(spans(7, '2026-12-22')).toEqual([[1, 5], [6, 12], [13, 19], [20, 22]]);
    expect(spans(2, '2027-01-03')).toEqual([[1, 7], [8, 14], [15, 21], [22, 28], [29, 31]]);
    expect(monthWeeks(dec, 7, '2026-11-30')).toEqual([]);
  });
  it('counts done days of the governing rows from the start date', () => {
    const habit = { id: 'h', target: 2, start_date: '2026-12-03' } as Habit;
    const log = (date: string, value: number) => ({ id: date, habit_id: 'h', date, value, updated_at: '2026-12-01T00:00:00Z', deleted_at: null }) as HabitLog;
    const logs = [log('2026-12-02', 2), log('2026-12-03', 2), log('2026-12-04', 1), log('2026-12-05', 3)];
    expect(doneCount(habit, logs, '2026-12-01', '2026-12-31')).toBe(2);
  });
  it('labels the habit time', () => {
    expect(timeLabel({ time_mode: 'prayer', prayer: 'asr', time_of_day: null })).toBe('بعد العصر');
    expect(timeLabel({ time_mode: 'time', prayer: null, time_of_day: '09:30:00' })).toBe('09:30');
    expect(timeLabel({ time_mode: 'any', prayer: null, time_of_day: null })).toBe('أي وقت');
  });
});
