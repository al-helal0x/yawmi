import { describe, expect, it } from 'vitest';
import type { Idea } from '@/shared/types/entities';
import { dayProgress } from './dayProgress';
import { dayTasks } from './dayTasks';

const TODAY = '2026-12-30';
const at = (d: number, h: number, m = 0) => new Date(2026, 11, d, h, m).toISOString();
const task = (id: string, o: Partial<Idea> = {}): Idea => ({
  id, user_id: 'u', created_at: at(1, 9), updated_at: at(30, 9), deleted_at: null,
  title: id, body: null, kind: 'task', status: 'active', priority: 0, tags: [], source: 'typed',
  remind_at: null, link_url: null, meta: {}, pinned: false, remind_date: TODAY, ...o,
});
const ids = (list: Idea[]) => list.map((t) => t.id);
const run = (list: Idea[], today = TODAY) => {
  const r = dayTasks(list, today);
  return { today: ids(r.today), tomorrow: ids(r.tomorrow), doneToday: ids(r.doneToday) };
};

describe('dayTasks', () => {
  it('empty input', () => {
    expect(run([])).toEqual({ today: [], tomorrow: [], doneToday: [] });
  });
  it('overdue and due today come before undated, even an urgent undated one', () => {
    const list = [task('none', { remind_date: null, priority: 3 }), task('late', { remind_date: '2026-11-02' }), task('now')];
    expect(run(list).today.slice(-1)).toEqual(['none']);
    expect(run(list).today.slice(0, 2).sort()).toEqual(['late', 'now']);
  });
  it('inside each part: urgent first, then newest first (tasks page order)', () => {
    const list = [
      task('old', { created_at: at(2, 9) }), task('new', { created_at: at(3, 9) }), task('urgent', { priority: 3 }),
      task('u-old', { remind_date: null, created_at: at(2, 9) }), task('u-urgent', { remind_date: null, priority: 3 }),
      task('u-new', { remind_date: null, created_at: at(3, 9) }),
    ];
    expect(run(list).today).toEqual(['urgent', 'new', 'old', 'u-urgent', 'u-new', 'u-old']);
  });
  it('tomorrow only: the day after tomorrow is in neither list', () => {
    const list = [task('tm', { remind_date: '2026-12-31' }), task('later', { remind_date: '2027-01-01' })];
    expect(run(list)).toEqual({ today: [], tomorrow: ['tm'], doneToday: [] });
  });
  it.each([
    ['2026-12-31', '2027-01-01'], ['2027-02-28', '2027-03-01'], ['2028-02-28', '2028-02-29'], ['2027-04-30', '2027-05-01'],
  ])('tomorrow of %s is %s', (today, next) => {
    expect(run([task('t', { remind_date: next })], today).tomorrow).toEqual(['t']);
  });
  it('uses the date of remind_at when remind_date is empty', () => {
    const list = [task('a', { remind_date: null, remind_at: at(30, 23, 59) }), task('b', { remind_date: null, remind_at: at(31, 0) })];
    expect(run(list)).toEqual({ today: ['a'], tomorrow: ['b'], doneToday: [] });
  });
  it('doneToday: ticked today whatever the date, most recent first; older ticks are left out', () => {
    const list = [
      task('first', { status: 'done', updated_at: at(30, 8) }),
      task('second', { status: 'done', updated_at: at(30, 12), remind_date: '2026-12-31' }),
      task('yesterday', { status: 'done', updated_at: at(29, 23, 59) }),
    ];
    expect(run(list)).toEqual({ today: [], tomorrow: [], doneToday: ['second', 'first'] });
  });
  it('ignores deleted, archived and non-task rows', () => {
    const list = [task('a', { deleted_at: at(30, 1) }), task('b', { status: 'archived' }), task('c', { kind: 'other' })];
    expect(run(list)).toEqual({ today: [], tomorrow: [], doneToday: [] });
  });
  it('does not mutate the input and agrees with dayProgress', () => {
    const list = [task('a', { created_at: at(2, 9) }), task('b', { created_at: at(3, 9) }), task('c', { status: 'done' })];
    const copy = structuredClone(list);
    const r = dayTasks(list, TODAY);
    expect(list).toEqual(copy);
    expect(dayProgress([], list, TODAY).total).toBe(r.today.length + r.doneToday.length);
  });
});
