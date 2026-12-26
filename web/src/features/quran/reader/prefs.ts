// Member 3 (phase 4, round H) — reader choices kept on this device only. Storage may be unavailable.
import { parsePage } from './pages';

export const FONT_SIZES = [22, 26, 30, 36, 42, 50] as const;
const DEFAULT_SIZE = 2;

const KEYS = { page: 'yawmi.quran.page', size: 'yawmi.quran.size', dark: 'yawmi.quran.dark' } as const;

const read = (k: string): string | null => {
  try { return localStorage.getItem(k); } catch { return null; }
};
const write = (k: string, v: string): void => {
  try { localStorage.setItem(k, v); } catch { /* the reader works without it */ }
};

export const lastPage = (): number | null => parsePage(read(KEYS.page));
export const saveLastPage = (page: number): void => write(KEYS.page, String(page));

export function fontStep(): number {
  const raw = read(KEYS.size);
  const n = raw === null ? NaN : Number(raw);
  return Number.isInteger(n) && n >= 0 && n < FONT_SIZES.length ? n : DEFAULT_SIZE;
}
export const saveFontStep = (step: number): void => write(KEYS.size, String(step));

export const darkMode = (): boolean => read(KEYS.dark) === '1';
export const saveDarkMode = (on: boolean): void => write(KEYS.dark, on ? '1' : '0');
