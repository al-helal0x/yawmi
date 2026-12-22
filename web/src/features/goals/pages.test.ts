import { describe, expect, it } from 'vitest';
import type { Activity, Goal } from '@/shared/types/entities';
import type { GoalDomain } from '@/shared/types/enums';
import { computeWeeklyReport, type ReportData } from '../reports/compute';
import { weeklyDoneByGoal, weeklyPagesByGoal } from './hooks';
import { isComplete, progressRows } from './progress';
import { parseQuickPages, quickLogPayload } from './quickLog';
import { pagesStrings } from './strings.pages';
import { suggestForGap } from './suggest';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const goal = (id: string, domain: GoalDomain, target: number, over: Partial<Goal> = {}): Goal => ({ ...base, id, title: `هدف ${id}`, domain, weekly_target_min: target, color: null, active: true, ...over });
const WEEK = '2026-12-19'; // Saturday
const NOW = new Date(2026, 11, 20, 10, 0);
const act = (goal_id: string, min: number, pages: number | null, daysAgo = 1, over: Partial<Activity> = {}): Activity => ({
  ...base, id: `a${Math.random()}`, goal_id, title: 't', domain: 'reading', started_at: new Date(2026, 11, 20 - daysAgo, 9, 0).toISOString(),
  duration_min: min, status: 'done', event_id: null, notes: null, pages, ...over,
});

describe('progress rows (contract §6)', () => {
  it('old goals (no unit / minutes): one minutes row, exactly as before; none without a target', () => {
    expect(progressRows({ weekly_target_min: 120 }, 30, 99)).toEqual([{ kind: 'minutes', done: 30, target: 120 }]);
    expect(progressRows({ weekly_target_min: 120, unit: 'minutes', weekly_target_pages: 0 }, 30, 0)).toEqual([{ kind: 'minutes', done: 30, target: 120 }]);
    expect(progressRows({ weekly_target_min: 0 }, 30, 0)).toEqual([]);
  });
  it('pages: one pages row', () => { expect(progressRows({ weekly_target_min: 0, unit: 'pages', weekly_target_pages: 50 }, 0, 20)).toEqual([{ kind: 'pages', done: 20, target: 50 }]); });
  it('both: two bars (minutes, pages)', () => {
    expect(progressRows({ weekly_target_min: 120, unit: 'both', weekly_target_pages: 50 }, 60, 20).map((r) => r.kind)).toEqual(['minutes', 'pages']);
  });
  it('complete only when every row reached its target', () => {
    expect(isComplete(progressRows({ weekly_target_min: 120, unit: 'both', weekly_target_pages: 50 }, 120, 20))).toBe(false);
    expect(isComplete(progressRows({ weekly_target_min: 120, unit: 'both', weekly_target_pages: 50 }, 120, 50))).toBe(true);
    expect(isComplete([])).toBe(false);
  });
});

describe('pages in logging', () => {
  it('quickLogPayload: minutes goals write exactly the old payload; pages add only the `pages` key', () => {
    const g = { id: 'g1', title: 'قراءة', domain: 'reading' as const };
    expect(quickLogPayload(g, 15, NOW)).not.toHaveProperty('pages');
    expect(quickLogPayload(g, 15, NOW, null)).not.toHaveProperty('pages');
    expect(quickLogPayload(g, 15, NOW, 0)).not.toHaveProperty('pages');
    expect(quickLogPayload(g, 15, NOW, 7)).toMatchObject({ duration_min: 15, status: 'done', pages: 7 });
  });
  it('parseQuickPages: empty = nothing, whole numbers (also Arabic digits), others invalid', () => {
    expect(parseQuickPages('')).toEqual({ ok: true, pages: null });
    expect(parseQuickPages('  ')).toEqual({ ok: true, pages: null });
    expect(parseQuickPages('12')).toEqual({ ok: true, pages: 12 });
    expect(parseQuickPages('١٢')).toEqual({ ok: true, pages: 12 });
    expect(parseQuickPages('0')).toEqual({ ok: true, pages: null });
    for (const bad of ['-3', '1.5', 'abc', '100001']) expect(parseQuickPages(bad).ok).toBe(false);
  });
  it('weekly pages per goal ignore planned, deleted and activities without pages; minutes are untouched', () => {
    const acts = [act('g', 30, 10), act('g', 30, null), act('g', 30, 5, 1, { status: 'planned' }), act('g', 30, 5, 1, { deleted_at: 'x' }), act('g', 30, 4, 20)];
    expect(weeklyPagesByGoal(acts, WEEK).get('g')).toBe(10);
    expect(weeklyDoneByGoal(acts, WEEK).get('g')).toBe(60);
  });
});

describe('«≈ N صفحة» in gap suggestions', () => {
  const run = (goals: Goal[], acts: Activity[], over: object = {}) => suggestForGap({ gapMin: 60, goals, activities: acts, weekStartISO: WEEK, now: NOW, ...over });
  const paceActs = [act('p', 30, 10), act('p', 30, 11)]; // 210 tenths/hour → 21 pages per hour
  it('pages goal with a pace: 60 minutes → ≈ 21', () => {
    expect(run([goal('p', 'reading', 200, { unit: 'pages', weekly_target_pages: 100 })], paceActs)[0].reason).toContain(pagesStrings.approxPages(21));
  });
  it('uses usableMin when given', () => {
    expect(run([goal('p', 'reading', 200, { unit: 'both', weekly_target_pages: 100 })], paceActs, { usableMin: 45 })[0].reason).toContain(pagesStrings.approxPages(15));
  });
  it('no pace → no number is invented', () => {
    expect(run([goal('p', 'reading', 200, { unit: 'both', weekly_target_pages: 100 })], [act('p', 20, 5)])[0].reason).not.toContain('≈');
    expect(run([goal('p', 'reading', 200, { unit: 'both', weekly_target_pages: 100 })], [])[0].reason).not.toContain('≈');
  });
  it('minutes goals never get the hint and the old reason is unchanged', () => {
    const acts = paceActs.map((a) => ({ ...a, goal_id: 'm' }));
    expect(run([goal('m', 'reading', 200)], acts)[0].reason).not.toContain('≈');
    expect(run([goal('m', 'reading', 200)], [], { now: undefined })[0].reason).toBe('متبقي لك 200 دقيقة من هدف القراءة هذا الأسبوع');
  });
  it('the hint never changes the order', () => {
    const gs = [goal('a', 'other', 100, { unit: 'both', weekly_target_pages: 50 }), goal('b', 'other', 100)];
    const acts = [act('a', 30, 10), act('a', 30, 11)];
    const stripped = (r: { goalId: string | null }[]) => r.map((x) => x.goalId);
    expect(stripped(run(gs, acts))).toEqual(stripped(run(gs, acts.map((a) => ({ ...a, pages: null })))));
  });
});

describe('reports: pages per goal', () => {
  const empty: ReportData = { goals: [], activities: [], sleep: [], journal: [], ideas: [], trips: [], events: [] };
  it('pages goals carry { target, done }; minutes goals have no pages key (old numbers unchanged)', () => {
    const data = { ...empty, goals: [goal('m', 'reading', 100), goal('p', 'reading', 100, { unit: 'both', weekly_target_pages: 40 })],
      activities: [act('p', 30, 12), act('p', 30, 8), act('m', 30, 5)] };
    const r = computeWeeklyReport(data, WEEK).goals;
    expect(r.find((g) => g.goal_id === 'm')).toEqual({ goal_id: 'm', title: 'هدف m', domain: 'reading', target_min: 100, done_min: 30 });
    expect(r.find((g) => g.goal_id === 'p')).toMatchObject({ target_min: 100, done_min: 60, pages: { target: 40, done: 20 } });
  });
});

describe('language', () => {
  it('pages strings contain no accounting/punishing wording', () => {
    const banned = ['فشل', 'تأخر', 'ضاع', 'فات', 'تقصير', 'عقاب', 'خسر', 'متأخر', 'late', 'missed', 'lost', 'failed'];
    const all = Object.values(pagesStrings).map((v) => (typeof v === 'function' ? v(1, 2) : v)).join(' ');
    for (const w of banned) expect(all).not.toContain(w);
  });
});
