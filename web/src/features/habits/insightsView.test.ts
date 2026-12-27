// Member 3 (round M) — helpers of the year, review and week stats screens.
import { describe, expect, it } from 'vitest';
import type { Habit, HabitLog, JournalEntry } from '@/shared/types/entities';
import { hoursLabel, moodWrite, yearDays } from './insightsView';

const base = { user_id: 'u', created_at: '2026-01-01T00:00:00Z', updated_at: '2026-01-01T00:00:00Z', deleted_at: null };
const habit: Habit = {
  ...base, id: 'h', title: 't', color: null, freq: 'daily', days_mask: 0, weekly_count: 0, time_mode: 'any', prayer: null,
  time_of_day: null, measure: 'check', target: 1, unit: null, goal_id: null, start_date: '2026-12-01', sort_order: 0, active: true,
};

describe('hoursLabel', () => {
  it.each([[0, '0.0'], [2, '0.0'], [3, '0.1'], [170, '2.8'], [200, '3.3']])('%i minutes', (min, label) => {
    expect(hoursLabel(min)).toBe(label);
  });
});

describe('yearDays', () => {
  it('shades only the days that are due and not in the future', () => {
    const log: HabitLog = { ...base, id: 'l', habit_id: 'h', date: '2026-12-01', value: 1 };
    const months = yearDays([habit], [log], 2026, '2026-12-02', 6);
    expect(months).toHaveLength(12);
    expect(months[10].every((x) => x === null)).toBe(true);
    expect(months[11].slice(0, 3)).toEqual([100, 0, null]);
  });
});

describe('moodWrite', () => {
  it('never sends the text of an existing entry', () => {
    const entry: JournalEntry = { ...base, id: 'e', entry_date: '2026-12-27', body: 'x', mood: null, energy: 3, audio_path: null };
    expect(moodWrite(entry, '2026-12-27', 4)).toEqual({ id: 'e', entry_date: '2026-12-27', mood: 4 });
  });
  it('creates today’s entry when there is none', () => {
    expect(moodWrite(undefined, '2026-12-27', 2)).toEqual({ entry_date: '2026-12-27', body: '', mood: 2 });
  });
});
