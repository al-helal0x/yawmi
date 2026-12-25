import { describe, expect, it } from 'vitest';
import { QURAN_ENABLE_SETTINGS, QURAN_ROWS } from '@/shared/quran/data';
import { DEFAULTS } from '../engine/quranEngine';
import { groupBySurah, overlaps, prepareAdd, ratingOf, surahLengths, type ExistingSegment } from './addMemorized';
import { DISABLE_VALUE, LIMITS, effectiveSettings, enableValue, formOf, isEnabled, mergeSettings, parseBounded } from './settings';
import { strings } from './strings';

describe('activation (§2)', () => {
  it('NULL = off; an object = on', () => {
    expect([isEnabled(null), isEnabled(undefined), isEnabled({}), isEnabled({ focus: {} })]).toEqual([false, false, true, true]);
    expect(isEnabled([] as unknown as Record<string, unknown>)).toBe(false);
  });
  it('enabling writes the fixed day axes (a fresh copy); disabling writes NULL', () => {
    const v = enableValue();
    expect(v).toEqual(QURAN_ENABLE_SETTINGS);
    expect(v).not.toBe(QURAN_ENABLE_SETTINGS);
    expect(Object.keys(v.focus as Record<string, number[]>).sort()).toEqual(['1', '2', '3', '4', '5', '6', '7']);
    expect((v.focus as Record<string, number[]>)['5']).toHaveLength(48); // surahs 67..114
    expect(DISABLE_VALUE).toBeNull();
  });
});

describe('settings (§2)', () => {
  it('shows the engine defaults for missing keys, and the saved values otherwise', () => {
    expect(effectiveSettings({ focus: {} })).toEqual({ near_min: DEFAULTS.near_min, far_min: DEFAULTS.far_min, sec_per_page: DEFAULTS.sec_per_page, rest_dow: DEFAULTS.rest_dow });
    expect(effectiveSettings({ near_min: 20, far_min: 30, sec_per_page: 90, rest_dow: [7, 5, 5] })).toEqual({ near_min: 20, far_min: 30, sec_per_page: 90, rest_dow: [5, 7] });
    expect(effectiveSettings({ near_min: 500, rest_dow: [9] }).near_min).toBe(DEFAULTS.near_min); // out of range → default
    expect(effectiveSettings(null).rest_dow).toEqual(DEFAULTS.rest_dow);
  });
  it('limits: near 0..120, far 0..240, seconds 30..600', () => {
    expect(LIMITS).toEqual({ near_min: { min: 0, max: 120 }, far_min: { min: 0, max: 240 }, sec_per_page: { min: 30, max: 600 } });
    const ok = (f: Partial<ReturnType<typeof formOf>>) => mergeSettings({}, { ...formOf(effectiveSettings({})), ...f }).ok;
    expect([ok({ near_min: '0' }), ok({ near_min: '120' }), ok({ near_min: '121' }), ok({ near_min: '-1' }), ok({ near_min: '' }), ok({ near_min: '1.5' })]).toEqual([true, true, false, false, false, false]);
    expect([ok({ far_min: '240' }), ok({ far_min: '241' }), ok({ sec_per_page: '30' }), ok({ sec_per_page: '29' }), ok({ sec_per_page: '600' }), ok({ sec_per_page: '601' })]).toEqual([true, false, true, false, true, false]);
    expect(mergeSettings({}, { ...formOf(effectiveSettings({})), far_min: '999' })).toEqual({ ok: false, field: 'far_min' });
  });
  it('merges with the saved object: focus and other keys are kept', () => {
    const cur = { focus: { '5': [67, 68] }, prompts: 4, near_min: 8 };
    const r = mergeSettings(cur, { near_min: '15', far_min: '20', sec_per_page: '100', rest_dow: [6, 5, 5] });
    expect(r).toEqual({ ok: true, value: { focus: { '5': [67, 68] }, prompts: 4, near_min: 15, far_min: 20, sec_per_page: 100, rest_dow: [5, 6] } });
    expect(cur.near_min).toBe(8); // the input is not mutated
  });
  it('rest days may be empty; Arabic digits are read', () => {
    expect(mergeSettings(null, { near_min: '٨', far_min: '١٢', sec_per_page: '١٢٠', rest_dow: [] })).toEqual({ ok: true, value: { near_min: 8, far_min: 12, sec_per_page: 120, rest_dow: [] } });
    expect(parseBounded('٥٠', 0, 100)).toBe(50);
  });
});

const rows = QURAN_ROWS;
const base = { fromSurah: 4, fromAyah: 1, toSurah: 4, toAyah: 14, rating: 8, isNew: false, today: '2026-12-25' };
describe('adding memorized (§3)', () => {
  it('splits by (page, surah) with rating10 = rating × 10 and memorized_on = today', () => {
    const p = prepareAdd(rows, [], base);
    expect(p).toEqual({ ok: true, skipped: [], toAdd: [
      { surah: 4, ayah_from: 1, ayah_to: 6, page: 77, halves: 2, rating10: 80, memorized_on: '2026-12-25', is_new: false },
      { surah: 4, ayah_from: 7, ayah_to: 11, page: 78, halves: 2, rating10: 80, memorized_on: '2026-12-25', is_new: false },
      { surah: 4, ayah_from: 12, ayah_to: 14, page: 79, halves: 2, rating10: 80, memorized_on: '2026-12-25', is_new: false }] });
  });
  it('is_new is carried to every segment; ratings 0 and 10 are valid', () => {
    const p = prepareAdd(rows, [], { ...base, rating: 0, isNew: true });
    expect(p.ok && p.toAdd.every((x) => x.is_new && x.rating10 === 0)).toBe(true);
    expect(prepareAdd(rows, [], { ...base, rating: 10 }).ok).toBe(true);
  });
  it('reversed or unknown range → neutral refusal, nothing to add', () => {
    expect(prepareAdd(rows, [], { ...base, toAyah: 0 })).toEqual({ ok: false, reason: 'range' });
    expect(prepareAdd(rows, [], { ...base, fromAyah: 10, toAyah: 2 })).toEqual({ ok: false, reason: 'range' });
    expect(prepareAdd(rows, [], { ...base, fromSurah: 115, toSurah: 115 })).toEqual({ ok: false, reason: 'range' });
    expect(prepareAdd(rows, [], { ...base, fromSurah: 5, toSurah: 4 })).toEqual({ ok: false, reason: 'range' });
    expect(prepareAdd(rows, [], { ...base, fromAyah: NaN })).toEqual({ ok: false, reason: 'range' });
  });
  it('rating must be a whole number 0..10', () => {
    for (const r of [-1, 11, 7.5, NaN]) expect(prepareAdd(rows, [], { ...base, rating: r })).toEqual({ ok: false, reason: 'rating' });
  });
  it('a segment that overlaps a live one (same surah and page, shared ayat) is skipped; counts are reported', () => {
    const live: ExistingSegment[] = [{ surah: 4, page: 78, ayah_from: 10, ayah_to: 20 }];
    const p = prepareAdd(rows, live, base);
    expect(p.ok && p.toAdd.map((x) => x.page)).toEqual([77, 79]);
    expect(p.ok && p.skipped.map((x) => x.page)).toEqual([78]);
  });
  it('deleted segments do not block; no shared ayah, other page or other surah do not overlap', () => {
    expect(prepareAdd(rows, [{ surah: 4, page: 77, ayah_from: 1, ayah_to: 6, deleted_at: 'x' }], base).ok && (prepareAdd(rows, [{ surah: 4, page: 77, ayah_from: 1, ayah_to: 6, deleted_at: 'x' }], base) as { toAdd: unknown[] }).toAdd).toHaveLength(3);
    const a = { surah: 4, page: 77, ayah_from: 1, ayah_to: 6 };
    expect(overlaps(a, { ...a, ayah_from: 6, ayah_to: 9 })).toBe(true);
    expect(overlaps(a, { ...a, ayah_from: 7, ayah_to: 9 })).toBe(false);
    expect(overlaps(a, { ...a, page: 78 })).toBe(false);
    expect(overlaps(a, { ...a, surah: 5 })).toBe(false);
  });
  it('everything already present → nothing to add', () => {
    const first = prepareAdd(rows, [], base);
    if (!first.ok) throw new Error('unreachable');
    const again = prepareAdd(rows, first.toAdd, base);
    expect(again.ok && again.toAdd).toEqual([]);
    expect(again.ok && again.skipped).toHaveLength(3);
  });
  it('surah lengths come from the position rows', () => {
    const l = surahLengths(rows);
    expect([l.length, l[0], l[1], l[113]]).toEqual([114, 7, 286, 6]);
    expect(l.reduce((a, b) => a + b, 0)).toBe(6236);
  });
});

describe('list (§3)', () => {
  const seg = (id: string, surah: number, page: number, ayah_from: number, extra = {}) => ({ id, surah, page, ayah_from, ayah_to: ayah_from + 2, halves: 2, rating10: 80, ...extra });
  it('groups live segments by surah ascending, ordered by page then ayah; deleted are hidden', () => {
    const g = groupBySurah([seg('a', 4, 78, 7), seg('b', 2, 5, 25), seg('c', 4, 77, 1), seg('d', 2, 3, 6, { deleted_at: 'x' }), seg('e', 4, 77, 0)]);
    expect(g.map((x) => [x.surah, x.segments.map((m) => m.id)])).toEqual([[2, ['b']], [4, ['e', 'c', 'a']]]);
  });
  it('rating shown as a whole 0..10 number, half up', () => { expect([ratingOf(80), ratingOf(85), ratingOf(0), ratingOf(100), ratingOf(84)]).toEqual([8, 9, 0, 10, 8]); });
});

describe('language', () => {
  it('no accounting wording; no Quran text (only names and numbers)', () => {
    const all = Object.values(strings).map((v) => (typeof v === 'function' ? (v as (a: number, b: number) => string)(1, 2) : Array.isArray(v) ? v.join(' ') : v)).join(' ');
    for (const w of ['فشل', 'تأخر', 'ضاع', 'تقصير', 'عقاب', 'خسر', 'نسي', 'ناقص']) expect(all).not.toContain(w);
    expect(strings.dow).toHaveLength(7);
  });
});
