// OWNER: Member 2 — tests for the «مهام اليوم» panel logic (contract §8).
import { describe, expect, it } from 'vitest';
import type { Idea } from '@/shared/types/entities';
import { dueState, isOpenTask, newTaskRow, pressingCount, taskTier, TASK_FIELDS, todayTasks, toggleTaskRow } from './todayTasks';

const TODAY = '2026-12-05';
const I = (o: Partial<Idea> & { id: string }): Idea => ({
  user_id: 'u', created_at: '2026-12-01T00:00:00Z', updated_at: '', deleted_at: null, title: o.id, body: null, kind: 'task', status: 'active', priority: 0, tags: [], source: 'typed',
  remind_at: null, link_url: null, meta: {}, pinned: false, remind_prayer: null, remind_offset_min: 0, remind_date: null, ...o,
});

describe('which ideas are tasks of the panel', () => {
  it('only kind=task AND status=active AND not deleted', () => {
    expect(isOpenTask(I({ id: 'a' }))).toBe(true);
    for (const o of [{ kind: 'plan' }, { status: 'done' }, { status: 'inbox' }, { status: 'archived' }, { deleted_at: '2026-12-02' }] as Partial<Idea>[]) expect(isOpenTask(I({ id: 'x', ...o }))).toBe(false);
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
  it('tiers and tie-breaks', () => {
    expect(todayTasks(ideas, TODAY).map((i) => i.id)).toEqual([
      'urgent-overdue', 'urgent-nodate',                                      // priority 3 (earliest due first, no date last)
      'overdue', 'due-today',                                                 // due today or overdue, earliest first
      'later', 'high-not-urgent', 'plain-old', 'plain-new',                   // other open tasks: dated first, then oldest first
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
