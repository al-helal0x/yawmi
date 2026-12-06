import { describe, expect, it } from 'vitest';
import type { Activity } from '@/shared/types/entities';
import { doneToday, parseQuickMinutes, QUICK_MINUTES, quickLogPayload } from './quickLog';
import { weeklyDoneByGoal } from './hooks';

const goal = { id: 'g1', title: 'حفظ القرآن', domain: 'quran' as const };
const act = (o: Partial<Activity>): Activity => ({ id: 'a', user_id: 'u', created_at: '', updated_at: '', deleted_at: null, goal_id: 'g1', title: 't', domain: 'quran', started_at: '2026-12-05T08:00:00', duration_min: 10, status: 'done', event_id: null, notes: null, ...o } as Activity);

describe('quick log payload (§9)', () => {
  const now = new Date(2026, 11, 5, 16, 30);
  it('presets are 5/10/15/20/30', () => expect([...QUICK_MINUTES]).toEqual([5, 10, 15, 20, 30]));
  it('one tap → done activity at now, goal domain, chosen minutes, explicit nulls', () => {
    expect(quickLogPayload(goal, 15, now)).toEqual({ goal_id: 'g1', title: 'حفظ القرآن', domain: 'quran', started_at: now.toISOString(), duration_min: 15, status: 'done', event_id: null, notes: null });
  });
  it('payload has no id/created_at (the table helper adds them)', () => { expect(quickLogPayload(goal, 5, now)).not.toHaveProperty('id'); });
});

describe('custom minutes field', () => {
  it('accepts whole minutes 1..1440, including Arabic digits and spaces', () => {
    expect([parseQuickMinutes('7'), parseQuickMinutes(' 45 '), parseQuickMinutes('١٢'), parseQuickMinutes('1440')]).toEqual([7, 45, 12, 1440]);
  });
  it('rejects empty, zero, negative, decimals, text, > 1440', () => {
    for (const bad of ['', ' ', '0', '-5', '2.5', '1e3', 'abc', '1441']) expect(parseQuickMinutes(bad)).toBeNull();
  });
});

describe('progress updates at once', () => {
  const now = new Date(2026, 11, 5, 16, 30);
  const before = [act({ id: '1', started_at: new Date(2026, 11, 5, 7).toISOString(), duration_min: 20 }), act({ id: '2', started_at: new Date(2026, 11, 4, 7).toISOString(), duration_min: 30 })];
  it('today total counts only today, done, with a goal; per goal or overall', () => {
    const more = [...before, act({ id: '3', status: 'planned', started_at: now.toISOString(), duration_min: 99 }), act({ id: '4', goal_id: null, started_at: now.toISOString() }), act({ id: '5', goal_id: 'g2', started_at: now.toISOString(), duration_min: 5 })];
    expect([doneToday(more, now, 'g1'), doneToday(more, now)]).toEqual([20, 25]);
  });
  it('adding the quick-logged activity raises both week progress and today', () => {
    const p = quickLogPayload(goal, 15, now);
    const after = [...before, act({ id: '9', ...p })];
    expect(doneToday(after, now, 'g1')).toBe(doneToday(before, now, 'g1') + 15);
    const week = '2026-12-05';   // 2026-12-05 is a Saturday: the week starts today
    expect(weeklyDoneByGoal(after, week).get('g1')).toBe(weeklyDoneByGoal(before, week).get('g1') as number + 15);
  });
});
