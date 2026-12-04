import { describe, expect, it } from 'vitest';
import type { Idea } from '@/shared/types/entities';
import { allTags, countByStatus, filterIdeas, localSearch, parseTags, sortIdeas } from './filter';

const idea = (o: Partial<Idea>): Idea => ({ id: Math.random().toString(), user_id: 'u', created_at: '', updated_at: '2026-11-15T10:00:00Z', deleted_at: null, title: 't', body: null, kind: 'other', status: 'inbox', priority: 0, tags: [], source: 'typed', remind_at: null, link_url: null, meta: {}, pinned: false, ...o });

describe('ideas helpers', () => {
  it('parseTags splits on comma/arabic comma/space, strips #, dedupes', () => {
    expect(parseTags('#عمل، دراسة, عمل  مشروع')).toEqual(['عمل', 'دراسة', 'مشروع']);
    expect(parseTags('  ')).toEqual([]);
  });
  it('filterIdeas by status, kind and tags (AND)', () => {
    const xs = [idea({ tags: ['a', 'b'], kind: 'book' }), idea({ tags: ['a'], kind: 'book' }), idea({ status: 'done' }), idea({ deleted_at: 'x' })];
    expect(filterIdeas(xs, { status: 'inbox', kind: 'all', tags: [] })).toHaveLength(2);
    expect(filterIdeas(xs, { status: 'inbox', kind: 'book', tags: ['a', 'b'] })).toHaveLength(1);
    expect(filterIdeas(xs, { status: 'inbox', kind: 'plan', tags: [] })).toHaveLength(0);
  });
  it('sortIdeas: pinned, then priority, then recency', () => {
    const a = idea({ title: 'a', priority: 1 }), b = idea({ title: 'b', pinned: true }), c = idea({ title: 'c', priority: 3 }), d = idea({ title: 'd', priority: 1, updated_at: '2026-11-16T10:00:00Z' });
    expect(sortIdeas([a, b, c, d]).map((i) => i.title)).toEqual(['b', 'c', 'd', 'a']);
  });
  it('localSearch matches every term in title or body', () => {
    const xs = [idea({ title: 'كتاب عن البرمجة' }), idea({ title: 'خطة', body: 'تعلّم البرمجة' }), idea({ title: 'رياضة' })];
    expect(localSearch(xs, 'البرمجة')).toHaveLength(2);
    expect(localSearch(xs, 'البرمجة كتاب')).toHaveLength(1);
    expect(localSearch(xs, '  ')).toHaveLength(3);
  });
  it('counts and tag list ignore deleted', () => {
    const xs = [idea({ tags: ['z', 'a'] }), idea({ status: 'active' }), idea({ deleted_at: 'x', tags: ['hidden'] })];
    expect(countByStatus(xs)).toEqual({ inbox: 1, active: 1, done: 0, archived: 0 });
    expect(allTags(xs)).toEqual(['a', 'z']);
  });
});

import { prayerReminderLabel } from './filter';
describe('prayerReminderLabel', () => {
  it('formats prayer + offset, null when unlinked', () => {
    expect(prayerReminderLabel({ remind_prayer: 'fajr', remind_offset_min: 15 })).toBe('الفجر + 15 د');
    expect(prayerReminderLabel({ remind_prayer: 'maghrib', remind_offset_min: -30 })).toBe('المغرب − 30 د');
    expect(prayerReminderLabel({ remind_prayer: 'isha', remind_offset_min: 0 })).toBe('عند العشاء');
    expect(prayerReminderLabel({ remind_prayer: null, remind_offset_min: 5 })).toBeNull();
    expect(prayerReminderLabel({})).toBeNull();
  });
});
