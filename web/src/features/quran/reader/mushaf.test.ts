// Member 3 (round N) — contracts/mushaf.md §2 against its vectors. The text is read from the bundled file.
import { describe, expect, it } from 'vitest';
import vectors from '../../../../../contracts/test_vectors/mushaf.json';
import raw from '../../../../public/quran/quran-uthmani.txt?raw';
import { SURAH_NAMES } from '@/shared/quran/data';
import { classifyGesture } from './gesture';
import { reciteUnits, search, splitBasmala, toggle, units } from './mushaf';
import { parseQuranText } from './quranText';
import { strings } from './strings';

const { ayat } = parseQuranText(raw);

describe('mushaf vectors', () => {
  it.each(vectors.ayat)('ayah $surah:$ayah', (v) => {
    const text = ayat.get(`${v.surah}:${v.ayah}`)!;
    const { basmala, rest } = splitBasmala(v.surah, v.ayah, text);
    expect(basmala !== null).toBe(v.basmala);
    expect(basmala === null ? rest : `${basmala} ${rest}`).toBe(text);
    const u = units(rest);
    expect(u.join(' ')).toBe(rest);
    expect(u.map((x) => x.split(' ').length)).toEqual(v.tokensPerUnit);
    expect(reciteUnits(rest).filter((x) => x.hidden).length).toBe(v.hidden);
  });

  it.each(vectors.search)('search "$q"', (v) => {
    expect(search(v.q, SURAH_NAMES)).toEqual({ page: v.page, surahs: v.surahs });
  });

  it.each(vectors.bookmarks)('bookmark at $at', (v) => {
    expect(toggle(v.start, v.surah, v.ayah, v.at)).toEqual(v.result);
  });

  it('joins a leading mark to the next word', () => {
    expect(units('۞ كلمة ۚ أخرى')).toEqual(['۞ كلمة ۚ', 'أخرى']);
  });
});

describe('page gestures', () => {
  it('turns on a sideways swipe: right is next', () => {
    expect(classifyGesture(80, 10, 200)).toBe('next');
    expect(classifyGesture(-80, 10, 900)).toBe('prev');
  });
  it('is a tap only when short and still', () => {
    expect(classifyGesture(3, -4, 120)).toBe('tap');
    expect(classifyGesture(3, -4, 700)).toBeNull();
    expect(classifyGesture(60, 90, 200)).toBeNull();
    expect(classifyGesture(30, 0, 200)).toBeNull();
  });
});

describe('surah frame', () => {
  it('words the ayah count', () => {
    expect(strings.ayahCount(3, '٣')).toBe('٣ آيات');
    expect(strings.ayahCount(30, '٣٠')).toBe('٣٠ آية');
    expect(strings.ayahCount(109, '١٠٩')).toBe('١٠٩ آيات');
    expect(strings.ayahCount(200, '٢٠٠')).toBe('٢٠٠ آية');
  });
});
