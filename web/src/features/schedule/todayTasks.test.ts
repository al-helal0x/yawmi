// OWNER: Member 2 — tests for the «مهام اليوم» panel logic (contract §8).
import { describe, expect, it } from 'vitest';
import type { Idea } from '@/shared/types/entities';
import tasksVector from '../../../../contracts/test_vectors/tasks.json';
import { dueState, isOpenTask, isUrgent, newTaskRow, pressingCount, taskTier, TASK_FIELDS, todayTasks, toggleTaskRow } from './todayTasks';

const TODAY = '2026-12-05';
const I = (o: Partial<Idea> & { id: string }): Idea => ({
  user_id: 'u', created_at: '2026-12-01T00:00:00Z', updated_at: '', deleted_at: null, title: o.id, body: null, kind: 'task', status: 'active', priority: 0, tags: [], source: 'typed',
  remind_at: null, link_url: null, meta: {}, pinned: false, remind_prayer: null, remind_offset_min: 0, remind_date: null, remind_before_min: [], group_name: null, ...o,
});

describe('which ideas are tasks of the panel', () => {
  it('rule K: kind=task AND status inbox or active AND not deleted', () => {
    expect(isOpenTask(I({ id: 'a' }))).toBe(true);
    expect(isOpenTask(I({ id: 'b', status: 'inbox' }))).toBe(true);
    for (const o of [{ kind: 'plan' }, { status: 'done' }, { status: 'archived' }, { deleted_at: '2026-12-02' }] as Partial<Idea>[]) expect(isOpenTask(I({ id: 'x', ...o }))).toBe(false);
  });
  it('rule K: urgent = priority >= 3', () => {
    expect([0, 2, 3, 4].map((priority) => isUrgent({ priority }))).toEqual([false, false, true, true]);
  });
});

describe('order: urgent first, then due today/overdue, then the rest', () => {
  const ideas = [
    I({ id: 'plain-new', created_at: '2026-12-04T00:00:00Z' }),
    I({ id: 'later', remind_date: '2026-12-09' }),
    I({ id: 'due-today', remind_date: TODAY }),
    I({ id: 'overdue', remind_date: '2026-12-01' }),
    I({ id: 'urgent-nodate', priority: 3 }),
    I({ id: 'urgent-overdue', priority: 3, remind_date: '2026-11-30' }),
    I({ id: 'plain-old', created_at: '2026-12-02T00:00:00Z' }),
    I({ id: 'high-not-urgent', priority: 2 }),
    I({ id: 'done', status: 'done', priority: 3 }),
    I({ id: 'idea', kind: 'other', priority: 3 }),
  ];
  it('groups and tie-breaks (newest first inside a group)', () => {
    expect(todayTasks(ideas, TODAY).map((i) => i.id)).toEqual([
      'urgent-nodate', 'urgent-overdue',                                      // priority >= 3 (same created_at → id order)
      'due-today', 'overdue',                                                 // due today or overdue (same created_at → id order)
      'plain-new', 'plain-old', 'high-not-urgent', 'later',                   // the rest: newest created_at first
    ]);
  });
  it('a task ticked in this session stays listed (so it can be un-ticked) until it is no longer kept', () => {
    const t = [I({ id: 'a', status: 'done' }), I({ id: 'b' }), I({ id: 'c', status: 'done' })];
    expect(todayTasks(t, TODAY).map((i) => i.id)).toEqual(['b']);
    expect(todayTasks(t, TODAY, new Set(['a'])).map((i) => i.id)).toEqual(['a', 'b']);
    expect(todayTasks([{ ...t[0], deleted_at: '2026-12-05' }], TODAY, new Set(['a']))).toEqual([]);
  });
  it('priority 2 is NOT urgent (urgent = priority 3 exactly)', () => {
    expect(taskTier(I({ id: 'a', priority: 2 }), TODAY)).toBe(2);
    expect(taskTier(I({ id: 'a', priority: 3 }), TODAY)).toBe(0);
  });
  it('a task due tomorrow is not pressing; a task due today or overdue is', () => {
    expect(taskTier(I({ id: 'a', remind_date: '2026-12-06' }), TODAY)).toBe(2);
    expect(taskTier(I({ id: 'a', remind_date: TODAY }), TODAY)).toBe(1);
    expect(taskTier(I({ id: 'a', remind_date: '2026-11-01' }), TODAY)).toBe(1);
    expect(pressingCount(ideas, TODAY)).toBe(4);
  });
  it('dueState labels', () => {
    expect(['2026-12-01', TODAY, '2026-12-09', null].map((d) => dueState({ remind_date: d }, TODAY))).toEqual(['overdue', 'today', 'later', 'none']);
  });
});

describe('quick add and tick', () => {
  it('quick add = title only: kind task, status active, source typed, nothing else set; empty title → null', () => {
    expect(newTaskRow('  شراء خبز  ')).toMatchObject({ title: 'شراء خبز', kind: 'task', status: 'active', priority: 0, source: 'typed', remind_date: null, pinned: false });
    expect(newTaskRow('   ')).toBeNull();
    expect(isOpenTask({ ...(newTaskRow('x') as any), deleted_at: null })).toBe(true);
  });
  it('ticking sets done, un-ticking sets active again; the whole row is sent back without generated/system columns', () => {
    const t = I({ id: 't', priority: 3, remind_date: TODAY, tags: ['بيت'] });
    const done = toggleTaskRow(t, true);
    expect(done).toMatchObject({ id: 't', status: 'done', priority: 3, remind_date: TODAY, tags: ['بيت'], kind: 'task', title: 't' });
    expect(Object.keys(done).sort()).toEqual(['id', ...TASK_FIELDS].sort());
    expect(done).not.toHaveProperty('search');
    expect(done).not.toHaveProperty('user_id');
    expect(toggleTaskRow({ ...t, status: 'done' }, false).status).toBe('active');
  });
});

describe('tasks.json (rule K — the judge)', () => {
  const v = tasksVector as any;
  const tasks: Idea[] = v.tasks.map((t: Partial<Idea> & { id: string }) => I(t));
  it('open order: urgent, then due/overdue, then the rest; newest created_at first inside each', () => {
    expect(todayTasks(tasks, v.today).map((i) => i.id)).toEqual(v.expected_open_order);
  });
  it('urgent set', () => {
    expect(todayTasks(tasks, v.today).filter(isUrgent).map((i) => i.id)).toEqual(v.expected_urgent);
  });
  it('the badge counts urgent + due/overdue open tasks', () => {
    expect(pressingCount(tasks, v.today)).toBe(4); // t9, t1 (urgent) + t3, t2 (due)
  });
});
