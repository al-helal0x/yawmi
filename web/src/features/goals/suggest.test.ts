import { describe, expect, it } from 'vitest';
import type { Activity, Goal } from '@/shared/types/entities';
import type { GoalDomain } from '@/shared/types/enums';
import { suggestForGap } from './suggest';

const WEEK = '2026-11-14'; // Saturday
const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const goal = (id: string, domain: GoalDomain, target: number, over: Partial<Goal> = {}): Goal => ({ ...base, id, title: `هدف ${id}`, domain, weekly_target_min: target, unit: 'minutes', weekly_target_pages: 0, color: null, active: true, ...over });
const act = (goal_id: string | null, min: number, started = '2026-11-15T10:00:00', over: Partial<Activity> = {}): Activity => ({ ...base, id: `a${Math.random()}`, goal_id, title: 't', domain: 'other', started_at: new Date(started).toISOString(), duration_min: min, status: 'done', event_id: null, notes: null, pages: null, ...over });
const run = (gapMin: number, goals: Goal[], activities: Activity[] = []) => suggestForGap({ gapMin, goals, activities, weekStartISO: WEEK });

describe('suggestForGap (algorithms.md §3)', () => {
  it('no goals → no suggestions', () => { expect(run(60, [])).toEqual([]); });
  it('gap under 15 minutes → no suggestions', () => { expect(run(14, [goal('g1', 'reading', 100)])).toEqual([]); });
  it('gap of exactly 15 is eligible', () => { expect(run(15, [goal('g1', 'reading', 100)])[0].minutes).toBe(15); });

  it('gap 20: minutes = min(remaining, gap, 120) rounded to 5', () => {
    const r = run(20, [goal('g1', 'reading', 300)]);
    expect(r).toHaveLength(1);
    expect(r[0].minutes).toBe(20);
  });
  it('gap 60: capped by the gap', () => { expect(run(60, [goal('g1', 'skill', 300)])[0].minutes).toBe(60); });
  it('gap 120: capped by 120 even when remaining is larger', () => { expect(run(120, [goal('g1', 'course', 600)])[0].minutes).toBe(120); });
  it('gap 200: still capped at 120', () => { expect(run(200, [goal('g1', 'course', 600)])[0].minutes).toBe(120); });
  it('capped by remaining and rounded to nearest 5', () => {
    const r = run(60, [goal('g1', 'other', 100)], [act('g1', 63)]); // remaining 37 → 35
    expect(r[0].minutes).toBe(35);
  });

  it('completed goal (remaining <= 0) is ignored, including over-achievement', () => {
    expect(run(60, [goal('g1', 'reading', 100)], [act('g1', 100)])).toEqual([]);
    expect(run(60, [goal('g1', 'reading', 100)], [act('g1', 130)])).toEqual([]);
  });
  it('only counts done activities of the current week', () => {
    const acts = [
      act('g1', 50, '2026-11-13T23:59:00'),            // previous week
      act('g1', 50, '2026-11-21T00:00:00'),            // next week
      act('g1', 50, '2026-11-16T10:00:00', { status: 'planned' }),
      act('g1', 50, '2026-11-16T10:00:00', { status: 'postponed' }),
      act('g1', 50, '2026-11-16T10:00:00', { deleted_at: '2026-11-17T00:00:00Z' }),
      act('g1', 20, '2026-11-14T00:00:00'),            // first instant of the week counts
    ];
    const r = run(60, [goal('g1', 'other', 100)], acts);
    expect(r[0].reason).toContain('80 دقيقة');
  });
  it('ignores inactive, soft-deleted and zero-target goals', () => {
    const gs = [goal('a', 'reading', 100, { active: false }), goal('b', 'reading', 100, { deleted_at: 'x' }), goal('c', 'reading', 0)];
    expect(run(60, gs)).toEqual([]);
  });

  it('most behind goal first (score = remaining / target)', () => {
    const gs = [goal('g1', 'other', 100), goal('g2', 'other', 100)];
    const r = run(60, gs, [act('g1', 80)]);
    expect(r.map((x) => x.goalId)).toEqual(['g2', 'g1']);
  });
  it('short gap (<30) boosts quran/reading ×1.5', () => {
    const gs = [goal('study', 'study', 100), goal('read', 'reading', 70)];
    const r = run(25, gs, [act('read', 20)]);        // reading base 50/70≈0.71 ×1.5 = 1.07 > study 1.0
    expect(r[0].goalId).toBe('read');
    expect(run(60, gs, [act('read', 20)])[0].goalId).toBe('study'); // no boost at 60
  });
  it('long gap (>=90) boosts course/study/skill ×1.5', () => {
    const gs = [goal('quran', 'quran', 100), goal('skill', 'skill', 100)];
    const acts = [act('skill', 20)]; // skill base 0.8 ×1.5 = 1.2 > quran 1.0
    expect(run(90, gs, acts)[0].goalId).toBe('skill');
    expect(run(89, gs, acts)[0].goalId).toBe('quran');  // 89 is not a long gap
    expect(run(29, [goal('study', 'study', 100), goal('quran', 'quran', 100)], [act('study', 0)])[0].goalId).toBe('quran'); // boosted at <30
  });
  it('tie → the goal with the oldest last activity first (never done = oldest)', () => {
    const gs = [goal('a', 'other', 100), goal('b', 'other', 100), goal('c', 'other', 100)];
    const acts = [act('a', 0, '2026-11-20T10:00:00'), act('b', 0, '2026-11-15T10:00:00')];
    expect(run(60, gs, acts).map((x) => x.goalId)).toEqual(['c', 'b', 'a']);
  });
  it('returns at most 3 suggestions', () => {
    const gs = ['a', 'b', 'c', 'd', 'e'].map((id) => goal(id, 'other', 100));
    expect(run(60, gs)).toHaveLength(3);
  });

  it('Arabic reason mentions remaining minutes and the goal domain', () => {
    const r = run(60, [goal('g1', 'reading', 120)], [act('g1', 30)]);
    expect(r[0].reason).toBe('متبقي لك 90 دقيقة من هدف القراءة هذا الأسبوع');
    expect(r[0]).toMatchObject({ goalId: 'g1', domain: 'reading', title: 'هدف g1' });
  });
  it("'other' domain goals use the goal title in the reason", () => {
    expect(run(60, [goal('g1', 'other', 50, { title: 'الرياضة' })])[0].reason).toContain('«الرياضة»');
  });
});
