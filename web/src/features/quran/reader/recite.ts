// Member 3 (round N) — recitation on the page (contracts/mushaf.md §6). Pure; works on the text it is given.
// Nothing is written anywhere: the state lives on the screen only.
import { reciteUnits, splitBasmala, type ReciteUnit } from './mushaf';

export interface AyahRef { surah: number; ayah: number }

export const ayahKey = (surah: number, ayah: number): string => `${surah}:${ayah}`;
export const unitKey = (surah: number, ayah: number, index: number): string => `${surah}:${ayah}:${index}`;

export const atOrAfter = (a: AyahRef, start: AyahRef): boolean =>
  a.surah > start.surah || (a.surah === start.surah && a.ayah >= start.ayah);

/** The display words of one ayah while reciting from `start`; `text` is without the basmala. */
export function ayahUnits(a: AyahRef, rest: string, start: AyahRef, revealed: ReadonlySet<string>): ReciteUnit[] {
  const active = atOrAfter(a, start);
  return reciteUnits(rest).map((u, i) => ({ text: u.text, hidden: active && u.hidden && !revealed.has(unitKey(a.surah, a.ayah, i)) }));
}

export interface PageAyah extends AyahRef { text: string }

/** The first ayah with a hidden word, and the keys of all its words; null when the page is fully shown. */
export function firstHidden(ayat: readonly PageAyah[], start: AyahRef, revealed: ReadonlySet<string>): (AyahRef & { keys: string[] }) | null {
  for (const a of ayat) {
    const u = ayahUnits(a, splitBasmala(a.surah, a.ayah, a.text).rest, start, revealed);
    if (u.some((x) => x.hidden)) return { surah: a.surah, ayah: a.ayah, keys: u.map((_, i) => unitKey(a.surah, a.ayah, i)) };
  }
  return null;
}

/** What «انسخ الآية» puts on the clipboard: the text as written, then where it is from. */
export const copyText = (text: string, reference: string): string => `${text}\n${reference}`;
