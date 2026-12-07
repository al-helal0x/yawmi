import { describe, expect, it } from 'vitest';
import type { Idea } from '@/shared/types/entities';
import { doneTasks, dueState, isUrgent, newTaskPayload, openTasks, toggledPriority, toggledStatus } from './tasks';
import { filterIdeas, countByStatus } from './filter';
import vector from '../../../../contracts/test_vectors/tasks.json';

const T = '2026-12-05';
const mk = (o: Partial<Idea>): Idea => ({
  id: 'x', user_id: 'u', created_at: '2026-12-01T08:00:00Z', updated_at: '2026-12-01T08:00:00Z', deleted_at: null,
  title: 't', body: null, kind: 'task', status: 'active', priority: 0, tags: [], source: 'typed', remind_at: null, link_url: null, meta: {}, pinned: false,
  remind_prayer: null, remind_offset_min: 0, remind_date: null, ...o,
} as Idea);
const ids = (l: Idea[]) => l.map((i) => i.id);

describe('quick task payload (§8)', () => {
  it('title only → kind task, active, not urgent, no due date, explicit defaults', () => {
    const p = newTaskPayload('  شراء حليب  ');
    expect(p).toMatchObject({ title: 'شراء حليب', kind: 'task', status: 'active', priority: 0, remind_date: null, remind_at: null, remind_prayer: null, source: 'typed', pinned: false, tags: [], meta: {} });
    expect(p).not.toHaveProperty('search');
  });
  it('empty / blank title → null', () => { expect(newTaskPayload('')).toBeNull(); expect(newTaskPayload('   ')).toBeNull(); });
});

describe('open task order', () => {
  it('urgent → due/overdue → newest', () => {
    const list = [
      mk({ id: 'old', created_at: '2026-11-01T00:00:00Z' }),
      mk({ id: 'new', created_at: '2026-12-04T00:00:00Z' }),
      mk({ id: 'due', remind_date: T, created_at: '2026-11-02T00:00:00Z' }),
      mk({ id: 'late', remind_date: '2026-12-01', created_at: '2026-11-03T00:00:00Z' }),
      mk({ id: 'future', remind_date: '2026-12-20', created_at: '2026-12-03T00:00:00Z' }),
      mk({ id: 'urgent', priority: 3, created_at: '2026-11-04T00:00:00Z' }),
    ];
    expect(ids(openTasks(list, T))).toEqual(['urgent', 'late', 'due', 'new', 'future', 'old']);
  });
  it('inside every group the newest created_at comes first (urgent ones too, due date does not reorder)', () => {
    const list = [mk({ id: 'u1', priority: 3, created_at: '2026-12-04T00:00:00Z' }), mk({ id: 'u2', priority: 3, remind_date: T }), mk({ id: 'n', priority: 2 })];
    expect(ids(openTasks(list, T))).toEqual(['u1', 'u2', 'n']);
  });
  it('open = inbox or active; ideas, done, archived and deleted are excluded', () => {
    const list = [mk({ id: 'a' }), mk({ id: 'idea', kind: 'project' }), mk({ id: 'd', status: 'done' }), mk({ id: 'i', status: 'inbox', created_at: '2026-12-03T00:00:00Z' }), mk({ id: 'ar', status: 'archived' }), mk({ id: 'del', deleted_at: '2026-12-02T00:00:00Z' })];
    expect(ids(openTasks(list, T))).toEqual(['i', 'a']);
  });
});

describe('done tasks, toggles, due state', () => {
  it('done = status done, newest completion first', () => {
    const list = [mk({ id: 'a', status: 'done', updated_at: '2026-12-02T00:00:00Z' }), mk({ id: 'b', status: 'done', updated_at: '2026-12-04T00:00:00Z' }), mk({ id: 'c' })];
    expect(ids(doneTasks(list))).toEqual(['b', 'a']);
  });
  it('tick / untick and urgent toggle', () => {
    expect(toggledStatus({ status: 'active' })).toBe('done'); expect(toggledStatus({ status: 'done' })).toBe('active');
    expect(toggledPriority({ priority: 0 })).toBe(3); expect(toggledPriority({ priority: 3 })).toBe(0);
  });
  it('dueState', () => {
    expect([dueState({ remind_date: null }, T), dueState({ remind_date: '2026-12-04' }, T), dueState({ remind_date: T }, T), dueState({ remind_date: '2026-12-06' }, T)]).toEqual(['none', 'overdue', 'today', 'later']);
  });
});

describe('the ideas list hides tasks by default', () => {
  const all = [mk({ id: 't', status: 'inbox' }), mk({ id: 'p', kind: 'project', status: 'inbox' })];
  const f = (kind: 'all' | 'task') => ({ status: 'inbox' as const, kind, tags: [] });
  it('kind=all excludes tasks; picking the task kind shows them', () => {
    expect(ids(filterIdeas(all, f('all')))).toEqual(['p']);
    expect(ids(filterIdeas(all, f('task')))).toEqual(['t']);
  });
  it('status counts of the default view exclude tasks', () => { expect(countByStatus(all).inbox).toBe(1); });
});

describe('contracts/test_vectors/tasks.json (rule K)', () => {
  const v = vector as unknown as { today: string; tasks: Partial<Idea>[]; expected_open_order: string[]; expected_urgent: string[] };
  const rows = v.tasks.map((t) => mk({ ...t, created_at: `${t.created_at}T08:00:00Z` }));
  it('open order = urgent, due/overdue, rest; newest first inside each group', () => {
    expect(ids(openTasks(rows, v.today))).toEqual(v.expected_open_order);
  });
  it('urgent = priority >= 3 among open tasks', () => {
    expect(ids(openTasks(rows, v.today).filter(isUrgent))).toEqual(v.expected_urgent);
  });
});
