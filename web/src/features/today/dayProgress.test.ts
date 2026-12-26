import { describe, expect, it } from 'vitest';
import type { Idea } from '@/shared/types/entities';
import { dayProgress } from './dayProgress';

const TODAY = '2026-12-31';
/** ISO timestamp of a local wall-clock moment, so the tests hold in any time zone. */
const at = (d: number, h: number, m = 0) => new Date(2026, 11, d, h, m).toISOString();
const task = (o: Partial<Idea> = {}): Idea => ({
  id: 't', user_id: 'u', created_at: at(1, 9), updated_at: at(31, 9), deleted_at: null,
  title: 'مهمة', body: null, kind: 'task', status: 'active', priority: 0, tags: [], source: 'typed',
  remind_at: null, link_url: null, meta: {}, pinned: false, remind_date: TODAY, ...o,
});
const steps = (...s: string[]) => s.map((status) => ({ status }));

describe('dayProgress', () => {
  it('nothing at all → 0 of 0', () => {
    expect(dayProgress([], [], TODAY)).toEqual({ done: 0, total: 0 });
  });
  it('a skipped step is in the total, not in done', () => {
    expect(dayProgress(steps('done', 'skipped', 'now', 'upcoming', 'planned'), [], TODAY)).toEqual({ done: 1, total: 5 });
  });
  it("tomorrow's task ticked today counts in both", () => {
    expect(dayProgress([], [task({ status: 'done', remind_date: '2027-01-01' })], TODAY)).toEqual({ done: 1, total: 1 });
  });
  it('a ticked task without a date counts when ticked today', () => {
    expect(dayProgress([], [task({ status: 'done', remind_date: null })], TODAY)).toEqual({ done: 1, total: 1 });
  });
  it('a task ticked on another day does not count; local midnight is the boundary', () => {
    const done = (updated_at: string) => task({ status: 'done', updated_at });
    expect(dayProgress([], [done(at(30, 23, 59))], TODAY)).toEqual({ done: 0, total: 0 });
    expect(dayProgress([], [done(at(31, 0, 0))], TODAY)).toEqual({ done: 1, total: 1 });
    expect(dayProgress([], [done(at(31, 23, 59))], TODAY)).toEqual({ done: 1, total: 1 });
  });
  it('open tasks: overdue and due today count; tomorrow and undated do not; inbox is open', () => {
    const list = [
      task({ remind_date: '2026-12-01' }), task(), task({ status: 'inbox' }),
      task({ remind_date: '2027-01-01' }), task({ remind_date: null }),
    ];
    expect(dayProgress([], list, TODAY)).toEqual({ done: 0, total: 3 });
  });
  it('uses the date of remind_at when remind_date is empty', () => {
    const list = [task({ remind_date: null, remind_at: at(31, 18) }), task({ remind_date: null, remind_at: at(32, 8) })];
    expect(dayProgress([], list, TODAY)).toEqual({ done: 0, total: 1 });
  });
  it('ignores deleted rows, archived tasks and other idea kinds', () => {
    const list = [
      task({ deleted_at: at(31, 10) }), task({ status: 'done', deleted_at: at(31, 10) }),
      task({ status: 'archived' }), task({ kind: 'other' }), task({ kind: 'other', status: 'done' }),
    ];
    expect(dayProgress([], list, TODAY)).toEqual({ done: 0, total: 0 });
  });
  it('steps and tasks add up', () => {
    const list = [task(), task({ status: 'done' })];
    expect(dayProgress(steps('done', 'skipped'), list, TODAY)).toEqual({ done: 2, total: 4 });
  });
});
