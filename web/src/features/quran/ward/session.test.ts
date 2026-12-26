import { describe, expect, it } from 'vitest';
import { orderQueue, parseSurah, planQueue, postpone, surahQueue, toggleAyah } from './session';

const queue = planQueue({ near: ['a'], block: ['b', 'c'], prompts: ['d', 'a'] });

describe('recitation session', () => {
  it('keeps the ward order without repeats', () => expect(queue.map((i) => `${i.id}:${i.kind}`)).toEqual(['a:near', 'b:block', 'c:block', 'd:prompts']));
  it('postpones to the end, again and again', () => {
    let later = postpone([], 'a');
    expect(orderQueue(queue, later).map((i) => i.id)).toEqual(['b', 'c', 'd', 'a']);
    later = postpone(postpone(later, 'b'), 'a');
    expect(orderQueue(queue, later).map((i) => i.id)).toEqual(['c', 'd', 'b', 'a']);
  });
  it('lists the live segments of one surah by ayah', () => {
    const rows = [
      { id: 'x', surah: 2, ayah_from: 20, deleted_at: null }, { id: 'y', surah: 2, ayah_from: 1, deleted_at: null },
      { id: 'z', surah: 3, ayah_from: 1, deleted_at: null }, { id: 'w', surah: 2, ayah_from: 5, deleted_at: '2026-01-01' },
    ];
    expect(surahQueue(rows, 2).map((i) => i.id)).toEqual(['y', 'x']);
  });
  it('reads ?surah=', () => {
    expect(parseSurah('114')).toBe(114);
    for (const bad of [null, '', '0', '115', '2.5', 'x']) expect(parseSurah(bad)).toBeNull();
  });
  it('marks and unmarks an ayah', () => {
    expect(toggleAyah(toggleAyah([], 7), 3)).toEqual([3, 7]);
    expect(toggleAyah([3, 7], 7)).toEqual([3]);
  });
});
