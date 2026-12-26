import { describe, expect, it } from 'vitest';
import type { Idea } from '@/shared/types/entities';
import { freeOptions, type FreeOptionsInput } from './freeOptions';

const task = (id: string): Idea => ({
  id, user_id: 'u', created_at: '2026-12-01T09:00:00Z', updated_at: '2026-12-01T09:00:00Z', deleted_at: null,
  title: `مهمة ${id}`, body: null, kind: 'task', status: 'active', priority: 0, tags: [], source: 'typed',
  remind_at: null, link_url: null, meta: {}, pinned: false,
});
const goal = (goalId: string) => ({ goalId, title: `هدف ${goalId}` });
const input = (o: Partial<FreeOptionsInput> = {}): FreeOptionsInput => ({ minutes: 30, today: [], tomorrow: [], quranRemaining: 0, gapSuggestions: [], ...o });
const keys = (o: Partial<FreeOptionsInput>) => freeOptions(input(o)).map((x) => `${x.kind}:${x.id ?? ''}`);

describe('freeOptions', () => {
  it('nothing at all → only «سأرتاح»', () => {
    expect(freeOptions(input())).toEqual([{ kind: 'rest', title: 'سأرتاح' }]);
  });
  it('order: today, tomorrow, quran, goals, rest — each list keeps its own order', () => {
    expect(keys({ today: [task('b'), task('a')], tomorrow: [task('c')], quranRemaining: 2, gapSuggestions: [goal('g2'), goal('g1')] }))
      .toEqual(['task:b', 'task:a', 'task:c', 'quran:', 'goal:g2', 'goal:g1', 'rest:']);
  });
  it('limits: 3 today, 3 tomorrow, 2 goals; unused places are not handed to another group', () => {
    const many = (p: string) => [1, 2, 3, 4, 5].map((n) => task(`${p}${n}`));
    expect(keys({ today: many('d'), tomorrow: many('t'), quranRemaining: 1, gapSuggestions: [goal('1'), goal('2'), goal('3')] }))
      .toEqual(['task:d1', 'task:d2', 'task:d3', 'task:t1', 'task:t2', 'task:t3', 'quran:', 'goal:1', 'goal:2', 'rest:']);
    expect(keys({ tomorrow: many('t') })).toEqual(['task:t1', 'task:t2', 'task:t3', 'rest:']);
  });
  it('titles come from the task and the goal; the ward shows what is left', () => {
    expect(freeOptions(input({ today: [task('a')], quranRemaining: 3, gapSuggestions: [goal('g')] })).map((x) => x.title))
      .toEqual(['مهمة a', 'ورد القرآن — المتبقي: 3', 'هدف g', 'سأرتاح']);
  });
  it('tasks and the ward are not filtered by the minutes', () => {
    for (const minutes of [10, 240]) expect(keys({ minutes, today: [task('a')], quranRemaining: 1 })).toEqual(['task:a', 'quran:', 'rest:']);
  });
});
