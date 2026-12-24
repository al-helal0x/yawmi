// OWNER: Member 2 — judges: quran_memory.json, quran_day_plan.json (every case). Numbers only, no Quran text.
import { describe, expect, it } from 'vitest';
import memory from '../../../../../contracts/test_vectors/quran_memory.json';
import dayPlan from '../../../../../contracts/test_vectors/quran_day_plan.json';
import {
  DEFAULTS, daysBetween, gradeErrors, halfUp, initialS10, nextS10, planDay, retrievability, segmentState,
  type QuranSettings, type QuranTest, type Segment,
} from './quranEngine';

describe('quran_memory.json', () => {
  for (const c of memory.cases) {
    it(c.name, () => {
      expect(segmentState(c.segment as Segment, c.tests as QuranTest[], c.today, DEFAULTS)).toEqual(c.expected);
    });
  }
});

describe('quran_day_plan.json', () => {
  it('the defaults of the vector file are the engine defaults', () => { expect(dayPlan.defaults).toEqual(DEFAULTS); });
  for (const c of dayPlan.cases) {
    it(c.name, () => {
      expect(planDay(c.segments as Segment[], c.tests as QuranTest[], c.today, c.settings as Partial<QuranSettings> | null)).toEqual(c.expected);
    });
  }
});

describe('building blocks', () => {
  it('halfUp is half-up with integers', () => {
    expect([halfUp(1, 2), halfUp(3, 2), halfUp(5, 10), halfUp(4, 10), halfUp(0, 7)]).toEqual([1, 2, 1, 0, 0]);
  });
  it('initialS10 steps at 55/70/75/80/85/90', () => {
    expect([0, 54, 55, 69, 70, 74, 75, 79, 80, 84, 85, 89, 90, 100].map(initialS10)).toEqual([30, 30, 60, 60, 100, 100, 140, 140, 210, 210, 300, 300, 450, 450]);
  });
  it('retrievability: 900 at t = s10/10 days, never below 0 days', () => {
    expect([retrievability(300, 30), retrievability(300, 0), retrievability(300, -5)]).toEqual([900, 1000, 1000]);
  });
  it('gradeErrors converts errors to a full-page equivalent', () => {
    const g = (e: number, h: number) => gradeErrors(e, h, DEFAULTS);
    expect([g(0, 2), g(1, 2), g(2, 2), g(3, 2), g(5, 2), g(6, 2), g(99, 2)]).toEqual(['fluent', 'minor', 'minor', 'struggled', 'struggled', 'forgot', 'forgot']);
    expect([g(1, 1), g(2, 1), g(3, 1)]).toEqual(['minor', 'struggled', 'forgot']);   // a half page doubles each error
  });
  it('nextS10 stays inside 10..1800 and a struggle keeps it', () => {
    expect([nextS10(10, 'forgot', 900), nextS10(1800, 'fluent', 0), nextS10(300, 'struggled', 800)]).toEqual([10, 1800, 300]);
    expect(nextS10(300, 'fluent', 800, true)).toBeGreaterThan(nextS10(300, 'fluent', 800, false));
    expect(nextS10(300, 'forgot', 800, true)).toBe(nextS10(300, 'forgot', 800, false));   // another reciter only boosts a gain
  });
  it('daysBetween counts UTC dates, across a leap day and a year', () => {
    expect([daysBetween('2028-02-28', '2028-03-01'), daysBetween('2026-12-31', '2027-01-01'), daysBetween('2027-01-10', '2026-12-31')]).toEqual([2, 1, -10]);
  });
});

describe('edges', () => {
  const seg: Segment = { id: 'a', surah: 4, page: 77, ayah_from: 1, halves: 2, rating10: 85, memorized_on: '2026-12-01', is_new: false };
  const t = (id: string, on: string, errors: number | null, o: Partial<QuranTest> = {}): QuranTest => ({ id, segment: 'a', tested_on: on, at: `${on}T06:00:00Z`, errors, start: null, other: false, ...o });

  it('log entries dated after today and entries of other segments are ignored', () => {
    const base = segmentState(seg, [], '2026-12-20');
    expect(segmentState(seg, [t('1', '2026-12-25', 0), { ...t('2', '2026-12-10', 9), segment: 'zzz' }], '2026-12-20')).toEqual(base);
  });
  it('the order of the log array never matters; ties are broken by `at` then id', () => {
    const log = [t('2', '2026-12-10', 0), t('1', '2026-12-10', 9, { at: '2026-12-10T05:00:00Z' }), t('3', '2026-12-05', 0)];
    expect(segmentState(seg, [...log].reverse(), '2026-12-20')).toEqual(segmentState(seg, log, '2026-12-20'));
  });
  it('a test with errors null and start null changes nothing', () => {
    expect(segmentState(seg, [t('1', '2026-12-10', null)], '2026-12-20')).toEqual(segmentState(seg, [], '2026-12-20'));
  });
  it('`errors: 0` counts (it is not «missing»)', () => {
    expect(segmentState(seg, [t('1', '2026-12-10', 0)], '2026-12-20').pass_days).toBe(1);
  });
  it('a retry is due only from the day AFTER the stumble', () => {
    const log = [t('1', '2026-12-10', 4)];
    expect([segmentState(seg, log, '2026-12-10').retry_cont, segmentState(seg, log, '2026-12-11').retry_cont]).toEqual([false, true]);
    expect(segmentState(seg, [...log, t('2', '2026-12-12', 0)], '2026-12-13').retry_cont).toBe(false);
  });
  it('a start result is a separate indicator from the continuation', () => {
    const s = segmentState(seg, [t('1', '2026-12-10', null, { start: 'none' })], '2026-12-11');
    expect([s.s10_cont, s.s10_start < s.s10_cont, s.retry_start, s.retry_cont, s.failing]).toEqual([300, true, true, false, false]);
  });
  it('planDay with no segments is empty and new memorisation is allowed', () => {
    expect(planDay([], [], '2026-12-23')).toEqual({ mode: 'normal', near: [], block: [], prompts: [], new_allowed: true, new_paused_reason: null });
  });
  it('planDay is the same for the same inputs, whatever the input order', () => {
    const segs: Segment[] = [1, 2, 3, 4].map((i) => ({ ...seg, id: `s${i}`, page: 77 + i, rating10: 60 + i }));
    const a = planDay(segs, [], '2026-12-23');
    expect(planDay([...segs].reverse(), [], '2026-12-23')).toEqual(a);
    expect(planDay(segs, [], '2026-12-23', {})).toEqual(a);
    expect(planDay(segs, [], '2026-12-23', null)).toEqual(a);
  });
  it('rest day (Friday) pauses new memorisation; a partial settings object keeps the other defaults', () => {
    const p = planDay([seg], [], '2026-12-25');   // Friday
    expect([p.new_allowed, p.new_paused_reason]).toEqual([false, 'rest_day']);
    expect(planDay([seg], [], '2026-12-25', { rest_dow: [] }).new_paused_reason).toBeNull();
  });
});
