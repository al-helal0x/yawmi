// Member 3 (round N) — the pure functions of contracts/mushaf.md §2 (reference: tools/mushaf_reference.py).
// No Quran text here: every function works on the text it is given.

const LETTER = /[\u0621-\u064a\u0671-\u06d3]/;
const TASHKEEL = /[\u064b-\u065f\u0670\u0640]/g;
const ARABIC_DIGITS = '٠١٢٣٤٥٦٧٨٩';

export interface ReciteUnit { text: string; hidden: boolean }
export interface SearchResult { page: number | null; surahs: number[] }
export interface Bookmark { surah: number; ayah: number; at: string }

/** In ayah 1 of every surah but 1 and 9, the basmala is the first four words. */
export function splitBasmala(surah: number, ayah: number, text: string): { basmala: string | null; rest: string } {
  if (ayah !== 1 || surah === 1 || surah === 9) return { basmala: null, rest: text };
  const t = text.split(' ');
  return { basmala: t.slice(0, 4).join(' '), rest: t.slice(4).join(' ') };
}

/** Display words: a token without a letter joins the word before it, or the next one if it comes first. */
export function units(text: string): string[] {
  const out: string[] = [];
  let lead: string[] = [];
  for (const tok of text.split(' ')) {
    if (LETTER.test(tok)) { out.push([...lead, tok].join(' ')); lead = []; }
    else if (out.length > 0) out[out.length - 1] += ` ${tok}`;
    else lead.push(tok);
  }
  return out;
}

export const reciteUnits = (text: string, visible = 2): ReciteUnit[] =>
  units(text).map((u, i) => ({ text: u, hidden: i >= visible }));

const norm = (s: string): string =>
  s.replace(TASHKEEL, '').trim()
    .replace(/^(سورة|سوره)\s+/, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي');

/** `names[0]` is surah 1. A number is both a page and a surah number; other text matches surah names. */
export function search(query: string, names: readonly string[]): SearchResult {
  const q = norm(query);
  if (!q) return { page: null, surahs: Array.from({ length: 114 }, (_, i) => i + 1) };
  const d = q.replace(/[٠-٩]/g, (c) => String(ARABIC_DIGITS.indexOf(c)));
  if (/^[0-9]+$/.test(d)) {
    const n = Number(d);
    return { page: n >= 1 && n <= 604 ? n : null, surahs: n >= 1 && n <= 114 ? [n] : [] };
  }
  return { page: null, surahs: names.flatMap((name, i) => (norm(name).includes(q) ? [i + 1] : [])) };
}

/** Newest first; marking a marked ayah removes it. */
export function toggle(marks: readonly Bookmark[], surah: number, ayah: number, at: string): Bookmark[] {
  const same = (m: Bookmark) => m.surah === surah && m.ayah === ayah;
  if (marks.some(same)) return marks.filter((m) => !same(m));
  return [{ surah, ayah, at }, ...marks];
}
