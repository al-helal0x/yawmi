// OWNER: Member 2 — 2-d acceptance: tomorrow's task is ticked from today and enters the counter.
import { describe, expect, it } from 'vitest';
import { dayProgress, dayTasks } from '@/features/today';
import type { Idea } from '@/shared/types/entities';
import { hhmmOn, toISODate } from '@/shared/lib/time';
import { freeMinutes, tabRows, timerInput } from './dayFree';
import { toggleTaskRow } from './todayTasks';

const TODAY = '2026-11-15';
const task = { id: 't', user_id: 'u', created_at: '', updated_at: '', deleted_at: null, title: 'مهمة الغد', kind: 'task', status: 'active', priority: 0, remind_date: '2026-11-16', remind_at: null } as unknown as Idea;

describe('tomorrow ticked from today', () => {
  it('counts in the progress, stays in its tab and can be un-ticked', () => {
    expect(toISODate(hhmmOn(TODAY, '12:00'))).toBe(TODAY);
    expect(dayProgress([], [task], TODAY)).toEqual({ done: 0, total: 0 });
    const done = { ...task, ...toggleTaskRow(task, true), updated_at: hhmmOn(TODAY, '12:00').toISOString() } as Idea;
    expect(dayProgress([], [done], TODAY)).toEqual({ done: 1, total: 1 });
    const lists = dayTasks([done], TODAY);
    const ticked = new Set(['t']);
    expect(tabRows(lists, ticked, 'tomorrow').map((i) => i.id)).toEqual(['t']);
    expect(tabRows(lists, ticked, 'today')).toEqual([]);
    const back = { ...done, ...toggleTaskRow(done, false) } as Idea;
    expect(dayProgress([], [back], TODAY)).toEqual({ done: 0, total: 0 });
  });
});

describe('free moment', () => {
  const at = (hm: string) => hhmmOn(TODAY, hm);
  const gaps = [{ start: at('10:00').toISOString(), end: at('11:00').toISOString(), minutes: 60, usableMinutes: 54 }];
  it('offers minutes only inside a gap with at least 10 usable', () => {
    expect(freeMinutes(gaps, at('10:00'), 10)).toBe(54);
    expect(freeMinutes(gaps, at('10:55'), 10)).toBeNull();
    expect(freeMinutes(gaps, at('09:00'), 10)).toBeNull();
  });
  it('a task starts the timer under its title without a goal', () => {
    expect(timerInput({ kind: 'task', id: 't', title: 'مهمة' }, 30, [])).toEqual({ mode: 'whole_gap', plannedMin: 30, goal: { goalId: null, title: 'مهمة', domain: 'other' } });
  });
});
