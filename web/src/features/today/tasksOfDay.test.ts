import { describe, expect, it } from 'vitest';
import vec from '../../../../contracts/test_vectors/day_tasks.json';
import type { Idea } from '@/shared/types/entities';
import { tasksOfDay } from './tasksOfDay';

const BASE = {
  user_id: 'u', title: 't', body: null, tags: [], source: 'typed' as const, link_url: null, meta: {}, pinned: false,
};
const toIdea = ({ deleted, ...t }: (typeof vec.tasks)[number]): Idea =>
  ({ ...BASE, ...t, deleted_at: deleted ? t.updated_at : null }) as Idea;

const run = (tasks: readonly Idea[], day: string, today: string) => {
  const r = tasksOfDay(tasks, day, today);
  return { open: r.open.map((t) => t.id), done: r.done.map((d) => ({ id: d.task.id, early: d.early })) };
};

describe('day_tasks.json — tasksOfDay', () => {
  const tasks = vec.tasks.map(toIdea);
  for (const c of vec.cases) it(c.name, () => { expect(run(tasks, c.day, c.today)).toEqual(c.expected); });
  it('does not depend on the input order, and leaves the input as it was', () => {
    const reversed = [...tasks].reverse();
    const before = reversed.map((t) => t.id);
    for (const c of vec.cases) expect(run(reversed, c.day, c.today)).toEqual(c.expected);
    expect(reversed.map((t) => t.id)).toEqual(before);
  });
});

describe('tasksOfDay — local dates', () => {
  const at = (d: number, h: number, m = 0) => new Date(2026, 11, d, h, m).toISOString();
  const task = (id: string, o: Partial<Idea>): Idea => ({
    ...BASE, id, kind: 'task', status: 'done', priority: 0, deleted_at: null,
    created_at: at(1, 9), updated_at: at(30, 9), remind_at: null, remind_date: '2026-12-31', ...o,
  });
  it('early is decided by the local day of the tick, on both sides of midnight', () => {
    const list = [task('before', { updated_at: at(30, 23, 59) }), task('after', { updated_at: at(31, 0, 1) })];
    expect(run(list, '2026-12-31', '2026-12-31').done).toEqual([{ id: 'after', early: false }, { id: 'before', early: true }]);
  });
  it('a task dated by remind_at alone belongs to the local date of that moment', () => {
    const list = [task('late-night', { status: 'active', remind_date: null, remind_at: at(31, 23, 59) })];
    expect(run(list, '2026-12-31', '2026-12-30').open).toEqual(['late-night']);
  });
});
