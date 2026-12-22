// OWNER: Member 2 — which tasks feed the card and the «قادم» list (contract §8).
import { describe, expect, it } from 'vitest';
import type { Idea } from '@/shared/types/entities';
import { dueDate, momentCandidates, upcomingTasks } from './upcomingTasks';

const TODAY = '2026-12-21';
const idea = (o: Partial<Idea>): Idea => ({ id: 'i', user_id: 'u', created_at: '', updated_at: '', deleted_at: null, title: 't', body: null, kind: 'task', status: 'inbox',
  priority: 0, tags: [], source: 'typed', remind_at: null, link_url: null, meta: {}, pinned: false, remind_prayer: null, remind_offset_min: 0, remind_date: null,
  remind_before_min: [], group_name: null, ...o } as unknown as Idea);

describe('momentCandidates', () => {
  it('only open tasks of today tied to a prayer; the group is normalised', () => {
    const rows = [
      idea({ id: 'a', remind_date: TODAY, remind_prayer: 'dhuhr', priority: 2, group_name: '  امتحان   نهائي ' }),
      idea({ id: 'b', remind_date: TODAY }),                                              // no prayer
      idea({ id: 'c', remind_date: '2026-12-22', remind_prayer: 'asr' }),                  // another day
      idea({ id: 'd', remind_date: TODAY, remind_prayer: 'asr', status: 'done' }),         // not open
      idea({ id: 'e', remind_date: TODAY, remind_prayer: 'asr', kind: 'book' }),           // not a task
    ];
    expect(momentCandidates(rows, TODAY)).toEqual([{ id: 'a', prayer: 'dhuhr', priority: 2, group: 'امتحان نهائي' }]);
  });
});

describe('upcomingTasks', () => {
  const now = new Date(2026, 11, 21, 10, 0);
  const at = (d: number, h: number, m = 0) => new Date(2026, 11, d, h, m).toISOString();
  it('dueDate: remind_date wins over remind_at', () => {
    expect([dueDate({ remind_date: '2026-12-25', remind_at: at(21, 9) }), dueDate({ remind_date: null, remind_at: at(23, 9) }), dueDate({ remind_date: null, remind_at: null })]).toEqual(['2026-12-25', '2026-12-23', null]);
  });
  it('next 7 days only, soonest first, no moment = not listed, past instants of today left out', () => {
    const rows = [
      idea({ id: 'late', remind_at: at(28, 9) }),                       // day 7: in
      idea({ id: 'far', remind_at: at(29, 9) }),                        // day 8: out
      idea({ id: 'none' }),
      idea({ id: 'past', remind_at: at(21, 8) }),                       // today, already passed
      idea({ id: 'soon', remind_at: at(21, 15) }),
      idea({ id: 'prayer', remind_date: '2026-12-22', remind_prayer: 'asr' }),
      idea({ id: 'done', remind_at: at(22, 9), status: 'done' }),
    ];
    expect(upcomingTasks(rows, TODAY, now).map((r) => r.idea.id)).toEqual(['soon', 'prayer', 'late']);
  });
});
