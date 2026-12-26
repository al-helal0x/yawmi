// OWNER: Member 2 — rows of the selected day (§4) and the free moment (§5).
import { describe, expect, it } from 'vitest';
import { dayProgress } from '@/features/today';
import type { Idea } from '@/shared/types/entities';
import { hhmmOn, toISODate } from '@/shared/lib/time';
import { dayRows, freeMinutes, timerInput } from './dayFree';
import { toggleTaskRow } from './todayTasks';

const TODAY = '2026-11-15';
const task = { id: 't', user_id: 'u', created_at: '', updated_at: '', deleted_at: null, title: 'مهمة الغد', kind: 'task', status: 'active', priority: 0, remind_date: '2026-11-16', remind_at: null } as unknown as Idea;

describe('rows of the selected day', () => {
  const at = hhmmOn(TODAY, '12:00').toISOString();
  const tick = (i: Idea, done: boolean) => ({ ...i, ...toggleTaskRow(i, done), updated_at: at }) as Idea;
  const view = (list: Idea[], day: string) => dayRows(list, day, TODAY).map((r) => [r.task.id, r.done]);

  it('a ticked upcoming task stays on its day, keeps its date and can be un-ticked', () => {
    expect(toISODate(hhmmOn(TODAY, '12:00'))).toBe(TODAY);
    const done = tick(task, true);
    expect(done.remind_date).toBe(task.remind_date);
    expect(view([done], '2026-11-16')).toEqual([['t', true]]);
    expect(view([done], TODAY)).toEqual([]);
    expect(dayProgress([], [done], TODAY)).toEqual({ done: 1, total: 1 });
    expect(view([tick(done, false)], '2026-11-16')).toEqual([['t', false]]);
  });
  it('lists open tasks before done ones, on a day after tomorrow too', () => {
    const later = { ...task, remind_date: '2026-11-20' };
    const list = [tick({ ...later, id: 'd' }, true), { ...later, id: 'o' }];
    expect(view(list, '2026-11-20')).toEqual([['o', false], ['d', true]]);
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
