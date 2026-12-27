// Member 3 (phase 4, round H) — reader choices kept on this device only. Storage may be unavailable.
import type { Bookmark } from './mushaf';
import { parsePage } from './pages';
import { themeFrom, type Theme } from './themes';

export const FONT_SIZES = [20, 23, 26, 30, 36, 42, 50] as const;
const DEFAULT_SIZE = 1;

const KEYS = { page: 'yawmi.quran.page', size: 'yawmi.quran.size2', oldSize: 'yawmi.quran.size', oldDark: 'yawmi.quran.dark', theme: 'yawmi.quran.theme', marks: 'yawmi.quran.marks' } as const;

const read = (k: string): string | null => {
  try { return localStorage.getItem(k); } catch { return null; }
};
const write = (k: string, v: string): void => {
  try { localStorage.setItem(k, v); } catch { /* the reader works without it */ }
};

export const lastPage = (): number | null => parsePage(read(KEYS.page));
export const saveLastPage = (page: number): void => write(KEYS.page, String(page));

const stored = (k: string): number => {
  const raw = read(k);
  const n = raw === null ? NaN : Number(raw);
  return Number.isInteger(n) && n >= 0 ? n : -1;
};

export function fontStep(): number {
  const n = stored(KEYS.size);
  if (n >= 0 && n < FONT_SIZES.length) return n;
  // a size chosen before round N: the same size now sits one step higher (22 became 23)
  const old = stored(KEYS.oldSize);
  return old >= 0 && old + 1 < FONT_SIZES.length ? old + 1 : DEFAULT_SIZE;
}
export const saveFontStep = (step: number): void => write(KEYS.size, String(step));

export const theme = (): Theme => themeFrom(read(KEYS.theme), read(KEYS.oldDark));
export const saveTheme = (t: Theme): void => write(KEYS.theme, t);

/** Broken or foreign entries are dropped. */
export function parseMarks(raw: string | null): Bookmark[] {
  try {
    const list: unknown = JSON.parse(raw ?? '[]');
    if (!Array.isArray(list)) return [];
    return list.filter((m): m is Bookmark =>
      !!m && Number.isInteger(m.surah) && Number.isInteger(m.ayah) && typeof m.at === 'string');
  } catch {
    return [];
  }
}
export const bookmarks = (): Bookmark[] => parseMarks(read(KEYS.marks));
export const saveBookmarks = (marks: Bookmark[]): void => write(KEYS.marks, JSON.stringify(marks));
