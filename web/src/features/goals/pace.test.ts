import { describe, expect, it } from 'vitest';
import vec from '../../../../contracts/test_vectors/pages_pace.json';
import type { Activity } from '@/shared/types/entities';
import { goalPaceTenths, pagesForGap, paceTenths, usesMinutes, usesPages } from './pace';

describe('pages_pace.json — pace_tenths', () => {
  for (const c of vec.pace) it(c.name, () => { expect(paceTenths(c.activities)).toBe(c.tenths); });
});
describe('pages_pace.json — pages_for_gap', () => {
  for (const c of vec.pages_for_gap) it(`${c.gap_min} min @ ${c.tenths}`, () => { expect(pagesForGap(c.gap_min, c.tenths)).toBe(c.pages); });
});

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const NOW = new Date(2026, 11, 20, 10, 0);
const act = (daysAgo: number, min: number, pages: number | null, over: Partial<Activity> = {}): Activity => ({
  ...base, id: `a${Math.random()}`, goal_id: 'g', title: 't', domain: 'reading', started_at: new Date(2026, 11, 20 - daysAgo, 9, 0).toISOString(),
  duration_min: min, status: 'done', event_id: null, notes: null, pages, ...over,
});
describe('goalPaceTenths (glue)', () => {
  it('uses done, non-deleted activities of the goal from the last 28 days that have pages', () => {
    const acts = [act(1, 30, 10), act(28, 30, 11), act(29, 600, 1), act(2, 60, 50, { status: 'planned' }), act(3, 60, 50, { deleted_at: 'x' }),
      act(1, 60, 50, { goal_id: 'other' }), act(1, 45, null), act(-1, 60, 50)];
    expect(goalPaceTenths('g', acts, NOW)).toBe(210);
  });
  it('null without enough data', () => { expect(goalPaceTenths('g', [act(1, 20, 5)], NOW)).toBeNull(); });
});
describe('units', () => {
  it('old goals (no unit or minutes) track minutes only', () => {
    expect([usesMinutes({}), usesPages({})]).toEqual([true, false]);
    expect([usesMinutes({ unit: 'minutes' }), usesPages({ unit: 'minutes' })]).toEqual([true, false]);
    expect([usesMinutes({ unit: 'pages' }), usesPages({ unit: 'pages' })]).toEqual([false, true]);
    expect([usesMinutes({ unit: 'both' }), usesPages({ unit: 'both' })]).toEqual([true, true]);
  });
});
