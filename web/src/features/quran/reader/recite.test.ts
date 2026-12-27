// Member 3 (round N) — recitation with FAKE words (never real ayat).
import { describe, expect, it } from 'vitest';
import { atOrAfter, ayahUnits, copyText, firstHidden, unitKey } from './recite';

const ayat = [
  // from ayah 2 on: ayah 1 would lose its first four words to the basmala
  { surah: 67, ayah: 2, text: 'اب جد هو' },
  { surah: 67, ayah: 3, text: 'حط كل من سع' },
  { surah: 67, ayah: 4, text: 'فص قر' },
];
const none = new Set<string>();
const hidden = (i: number, ayah: number, revealed = none) =>
  ayahUnits(ayat[i], ayat[i].text, { surah: 67, ayah }, revealed).map((u) => u.hidden);

describe('recite on the page', () => {
  it('keeps two words and hides the rest', () => {
    expect(hidden(1, 2)).toEqual([false, false, true, true]);
    expect(hidden(2, 2)).toEqual([false, false]);
  });
  it('shows the ayat before the chosen one', () => {
    expect(hidden(0, 3)).toEqual([false, false, false]);
    expect(atOrAfter({ surah: 68, ayah: 1 }, { surah: 67, ayah: 5 })).toBe(true);
    expect(atOrAfter({ surah: 67, ayah: 30 }, { surah: 68, ayah: 1 })).toBe(false);
  });
  it('reveals a word, then the first ayah that still has hidden words', () => {
    expect(hidden(1, 2, new Set([unitKey(67, 3, 2)]))).toEqual([false, false, false, true]);
    const start = { surah: 67, ayah: 2 };
    const first = firstHidden(ayat, start, none)!;
    expect(first.ayah).toBe(2);
    const second = firstHidden(ayat, start, new Set(first.keys))!;
    expect(second.ayah).toBe(3);
    expect(firstHidden(ayat, start, new Set([...first.keys, ...second.keys]))).toBeNull();
  });
  it('copies the text as written, then the reference', () => {
    expect(copyText('  اب  جد ', 'مرجع')).toBe('  اب  جد \nمرجع');
  });
});
