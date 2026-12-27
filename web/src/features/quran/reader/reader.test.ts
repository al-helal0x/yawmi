// Member 3 (phase 4, round H) — the reader with a FAKE text (never real ayat), and the 604 pages.
import { describe, expect, it } from 'vitest';
import { QURAN_ROWS } from '@/shared/quran/data';
import { PAGE_COUNT, firstPageOfJuz, firstPageOfSurah, pageInfo, pageOfAyah, parsePage, toArabicDigits } from './pages';
import { createQuranLoader, parseQuranText } from './quranText';

const FAKE = '1|1|نص وهمي أ\r\n\r\n# سطر تعليق\n1|2|  نص وهمي ب  \n#1|3|ليست آية\n1|3|نص|وهمي ج\n\n# إشعار\n';

describe('quran text', () => {
  it('skips blank and # lines and keeps the text as written', () => {
    const t = parseQuranText(FAKE);
    expect([...t.ayat.keys()]).toEqual(['1:1', '1:2', '1:3']);
    expect(t.ayat.get('1:2')).toBe('  نص وهمي ب  ');
    expect(t.notice).toBe('سطر تعليق\n1|3|ليست آية\nإشعار');
  });

  it('returns an inclusive range and reads the file once', async () => {
    let reads = 0;
    const q = createQuranLoader(async () => { reads++; return FAKE; });
    expect(await q.loadAyat(1, 2, 3)).toEqual(['  نص وهمي ب  ', 'نص|وهمي ج']);
    expect(await q.loadAyat(1, 1, 1)).toEqual(['نص وهمي أ']);
    expect(reads).toBe(1);
  });

  it('rejects a reversed or unknown range', async () => {
    const q = createQuranLoader(async () => FAKE);
    await expect(q.loadAyat(1, 3, 2)).rejects.toThrow();
    await expect(q.loadAyat(1, 3, 4)).rejects.toThrow();
    await expect(q.loadAyat(2, 1, 1)).rejects.toThrow();
  });

  it('tries again after a failed read, and treats a file without ayat as failed', async () => {
    const answers = ['<!doctype html>', FAKE];
    const q = createQuranLoader(async () => answers.shift() ?? '');
    await expect(q.loadAyat(1, 1, 1)).rejects.toThrow();
    expect(await q.loadAyat(1, 1, 1)).toEqual(['نص وهمي أ']);
  });
});

describe('mushaf pages', () => {
  it('has pages 1..604 covering every ayah once, in order', () => {
    const seen: string[] = [];
    for (let p = 1; p <= PAGE_COUNT; p++) {
      const info = pageInfo(p);
      expect(info, `page ${p}`).not.toBeNull();
      for (const g of info!.groups) for (let a = g.from; a <= g.to; a++) seen.push(`${g.surah}:${a}`);
    }
    expect(seen).toEqual(QURAN_ROWS.map((r) => `${r[0]}:${r[1]}`));
    expect(pageInfo(0)).toBeNull();
    expect(pageInfo(PAGE_COUNT + 1)).toBeNull();
  });

  it('knows where every surah and juz starts', () => {
    expect(firstPageOfSurah(1)).toBe(1);
    expect(firstPageOfSurah(2)).toBe(2);
    expect(firstPageOfSurah(114)).toBe(604);
    expect(firstPageOfSurah(115)).toBeNull();
    for (let j = 1; j <= 30; j++) expect(firstPageOfJuz(j), `juz ${j}`).not.toBeNull();
  });

  it('knows the page of an ayah', () => {
    expect(pageOfAyah(1, 1)).toBe(1);
    expect(pageOfAyah(67, 1)).toBe(562);
    expect(pageOfAyah(114, 6)).toBe(604);
    expect(pageOfAyah(1, 8)).toBeNull();
  });

  it('reads a page number, Arabic digits included', () => {
    expect(parsePage('1')).toBe(1);
    expect(parsePage(' ٦٠٤ ')).toBe(604);
    for (const bad of ['0', '605', '1.5', '-3', 'x', '', null]) expect(parsePage(bad)).toBeNull();
    expect(toArabicDigits(286)).toBe('٢٨٦');
  });
});
