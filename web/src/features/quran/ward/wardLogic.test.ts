// OWNER: Member 2 — adapter, stable list, recitation rows and labels of «ورد اليوم». Uses quran_day_plan.json for the list.
import { describe, expect, it } from 'vitest';
import dayPlan from '../../../../../contracts/test_vectors/quran_day_plan.json';
import type { QuranSegmentRow, QuranTestRow } from '@/shared/types/entities';
import { SURAH_NAMES } from '@/shared/quran/data';
import { planDay, type QuranSettings, type QuranTest, type Segment } from '../engine/quranEngine';
import {
  blockTest, CANNOT_CONTINUE, doneToday, parseErrorAyat, parseErrors, promptLabel, promptTest, segmentLabel, toEngineSegments, toEngineTests, wardCounts, wardPlan,
} from './wardLogic';

const base = { user_id: 'u', created_at: '', updated_at: '', deleted_at: null };
const segRow = (o: Partial<QuranSegmentRow> = {}): QuranSegmentRow => ({ ...base, id: 's1', surah: 4, ayah_from: 1, ayah_to: 10, page: 77, halves: 2, rating10: 70, memorized_on: '2026-12-01', is_new: false, ...o });
const testRow = (o: Partial<QuranTestRow> = {}): QuranTestRow => ({ ...base, id: 't1', segment_id: 's1', tested_on: '2026-12-20', at: '2026-12-20T06:00:00Z', errors: 0, start: null, other: false, error_ayat: [], ...o });

describe('adapter to the engine', () => {
  it('drops deleted segments', () => {
    expect(toEngineSegments([segRow(), segRow({ id: 's2', deleted_at: '2026-12-02T00:00:00Z' })]).map((g) => g.id)).toEqual(['s1']);
    expect(toEngineSegments([segRow()])[0]).toEqual({ id: 's1', surah: 4, page: 77, ayah_from: 1, halves: 2, rating10: 70, memorized_on: '2026-12-01', is_new: false });
  });
  it('drops deleted tests and tests without a segment; maps segment_id to segment', () => {
    const out = toEngineTests([testRow(), testRow({ id: 't2', deleted_at: '2026-12-21T00:00:00Z' }), testRow({ id: 't3', segment_id: null })]);
    expect(out.map((t) => [t.id, t.segment])).toEqual([['t1', 's1']]);
  });
  it('`at` is normalised to one ISO format (the engine compares it as text)', () => {
    expect(toEngineTests([testRow({ at: '2026-12-20T09:00:00+03:00' })])[0].at).toBe('2026-12-20T06:00:00.000Z');
    expect(toEngineTests([testRow({ at: 'not a date' })])).toEqual([]);
  });
  it('an unknown `start` text counts as none; errors 0 is kept', () => {
    expect(toEngineTests([testRow({ start: 'weird', errors: 0 })])[0]).toMatchObject({ start: null, errors: 0 });
    expect(toEngineTests([testRow({ start: 'cued', errors: null })])[0]).toMatchObject({ start: 'cued', errors: null });
  });
});

describe('the list stays put during the day', () => {
  const c = dayPlan.cases.find((x) => x.name.startsWith('stumble on the new part'))!;
  const segs = c.segments as Segment[];
  const tests = c.tests as QuranTest[];
  const settings = c.settings as Partial<QuranSettings> | null;
  const before = tests.filter((t) => t.tested_on < c.today);

  it('the vector has a test dated today (that is what makes it a good case)', () => {
    expect(tests.some((t) => t.tested_on === c.today)).toBe(true);
  });
  it('near / block / prompts / mode come from tests before today only', () => {
    const p = wardPlan(segs, tests, c.today, settings);
    const stable = planDay(segs, before, c.today, settings);
    expect([p.mode, p.near, p.block, p.prompts]).toEqual([stable.mode, stable.near, stable.block, stable.prompts]);
  });
  it('new_allowed / reason come from ALL tests (a stumble today pauses new memorisation)', () => {
    const p = wardPlan(segs, tests, c.today, settings);
    expect([p.new_allowed, p.new_paused_reason]).toEqual([c.expected.new_allowed, c.expected.new_paused_reason]);
    expect(wardPlan(segs, before, c.today, settings).new_paused_reason).not.toBe(p.new_paused_reason);
  });
  it('recording changes nothing in the lists', () => {
    const none = wardPlan(segs, before, c.today, settings);
    const more = wardPlan(segs, [...tests, { id: 'x', segment: segs[0].id, tested_on: c.today, at: `${c.today}T20:00:00.000Z`, errors: 0, start: null, other: false }], c.today, settings);
    expect([more.near, more.block, more.prompts]).toEqual([none.near, none.block, none.prompts]);
  });
  it('every other vector case: lists equal the engine on the log before today', () => {
    for (const x of dayPlan.cases) {
      const p = wardPlan(x.segments as Segment[], x.tests as QuranTest[], x.today, x.settings as Partial<QuranSettings> | null);
      const s = planDay(x.segments as Segment[], (x.tests as QuranTest[]).filter((t) => t.tested_on < x.today), x.today, x.settings as Partial<QuranSettings> | null);
      expect([p.near, p.block, p.prompts]).toEqual([s.near, s.block, s.prompts]);
    }
  });
  it('done today + counts', () => {
    const p = wardPlan(segs, tests, c.today, settings);
    const done = doneToday(tests, c.today);
    expect(done.has('new4')).toBe(true);
    const counts = wardCounts(p, done);
    expect(counts.total).toBe(p.near.length + p.block.length + p.prompts.length);
    expect(counts.done).toBe([...p.near, ...p.block, ...p.prompts].filter((id) => done.has(id)).length);
  });
});

describe('recitation input', () => {
  it('errors: 0..98 only; 99 is its own button', () => {
    expect(['0', '5', ' 12 ', '98'].map(parseErrors)).toEqual([0, 5, 12, 98]);
    expect(['', ' ', '99', '100', '-1', '2.5', 'abc', '٣'].map(parseErrors)).toEqual([null, null, null, null, null, null, null, null]);
    expect(CANNOT_CONTINUE).toBe(99);
  });
  it('error ayat: inside the segment, unique, ascending; anything else rejects the whole input', () => {
    expect(parseErrorAyat('7, 5 ،7', 1, 10)).toEqual([5, 7]);
    expect(parseErrorAyat('', 1, 10)).toEqual([]);
    expect([parseErrorAyat('11', 1, 10), parseErrorAyat('0', 1, 10), parseErrorAyat('5,x', 1, 10), parseErrorAyat('2.5', 1, 10)]).toEqual([null, null, null, null]);
  });
  const now = new Date('2026-12-21T07:30:00Z');
  it('a block recitation is one new row with errors and no start', () => {
    expect(blockTest('s1', 0, '2026-12-21', now)).toEqual({ segment_id: 's1', tested_on: '2026-12-21', at: '2026-12-21T07:30:00.000Z', errors: 0, start: null, other: false, error_ayat: [] });
    expect(blockTest('s1', 99, '2026-12-21', now, { other: true, errorAyat: [3] })).toMatchObject({ errors: 99, other: true, error_ayat: [3] });
  });
  it('a prompt recitation is one new row with start and no errors', () => {
    for (const s of ['direct', 'cued', 'none'] as const) expect(promptTest('s1', s, '2026-12-21', now)).toMatchObject({ errors: null, start: s, error_ayat: [], other: false });
    expect(promptTest('s1', 'direct', '2026-12-21', now, { other: true }).other).toBe(true);
  });
});

describe('labels (surah names and numbers only)', () => {
  it('segment: surah, ayat, page, page or half', () => {
    expect(segmentLabel({ surah: 4, ayah_from: 1, ayah_to: 10, page: 77, halves: 2 }, SURAH_NAMES)).toBe('النساء 1–10 · صفحة 77 · صفحة');
    expect(segmentLabel({ surah: 2, ayah_from: 5, ayah_to: 5, page: 2, halves: 1 }, SURAH_NAMES)).toBe('البقرة 5 · صفحة 2 · نصف صفحة');
  });
  it('prompt: only the surah, the first ayah and the page', () => {
    expect(promptLabel({ surah: 67, ayah_from: 1, page: 562 }, SURAH_NAMES)).toBe('الملك، الآية 1 (صفحة 562)');
    expect(promptLabel({ surah: 999, ayah_from: 1, page: 1 }, SURAH_NAMES)).toContain('999');
  });
});
