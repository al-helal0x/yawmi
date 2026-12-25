// Member 3 (phase 4, round G) — activation and settings of «محفوظي» (contracts/quran_ui.md §2). Pure; numbers only.
import { DEFAULTS } from '../engine/quranEngine';
import { QURAN_ENABLE_SETTINGS } from '@/shared/quran/data';

export const LIMITS = {
  near_min: { min: 0, max: 120 },
  far_min: { min: 0, max: 240 },
  sec_per_page: { min: 30, max: 600 },
} as const;
export type NumericKey = keyof typeof LIMITS;
export const NUMERIC_KEYS: NumericKey[] = ['near_min', 'far_min', 'sec_per_page'];

export type QuranSetting = Record<string, unknown> | null | undefined;
/** `user_settings.quran`: NULL (or anything that is not an object) = the feature is off. */
export const isEnabled = (q: QuranSetting): q is Record<string, unknown> => q != null && typeof q === 'object' && !Array.isArray(q);

/** The value written when the feature is switched on (the fixed day axes); a fresh copy. */
export const enableValue = (): Record<string, unknown> => JSON.parse(JSON.stringify(QURAN_ENABLE_SETTINGS)) as Record<string, unknown>;
/** Switching off writes NULL; segments and the log are never touched. */
export const DISABLE_VALUE = null;

const isInt = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v);
const isDows = (v: unknown): v is number[] => Array.isArray(v) && v.every((d) => isInt(d) && d >= 1 && d <= 7);

export interface EditableSettings { near_min: number; far_min: number; sec_per_page: number; rest_dow: number[] }
/** Values shown in the form: the saved ones, else the engine defaults (a missing or invalid key shows its default). */
export function effectiveSettings(q: QuranSetting): EditableSettings {
  const o = isEnabled(q) ? q : {};
  const pickN = (k: NumericKey): number => {
    const v = o[k];
    return isInt(v) && v >= LIMITS[k].min && v <= LIMITS[k].max ? v : DEFAULTS[k];
  };
  return { near_min: pickN('near_min'), far_min: pickN('far_min'), sec_per_page: pickN('sec_per_page'), rest_dow: isDows(o.rest_dow) ? [...new Set(o.rest_dow)].sort((a, b) => a - b) : [...DEFAULTS.rest_dow] };
}

/** whole number inside [min, max] from a text field (Arabic digits accepted); null when invalid */
export function parseBounded(raw: string, min: number, max: number): number | null {
  const t = raw.trim().replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)));
  if (!/^\d+$/.test(t)) return null;
  const n = Number(t);
  return n >= min && n <= max ? n : null;
}

export interface SettingsForm { near_min: string; far_min: string; sec_per_page: string; rest_dow: number[] }
export const formOf = (e: EditableSettings): SettingsForm => ({ near_min: String(e.near_min), far_min: String(e.far_min), sec_per_page: String(e.sec_per_page), rest_dow: e.rest_dow });

export type SettingsResult = { ok: true; value: Record<string, unknown> } | { ok: false; field: NumericKey };
/** Merges the edited fields into the saved object: `focus` and every other key stay as they are. */
export function mergeSettings(current: QuranSetting, f: SettingsForm): SettingsResult {
  const out: Record<string, unknown> = {};
  for (const k of NUMERIC_KEYS) {
    const n = parseBounded(f[k], LIMITS[k].min, LIMITS[k].max);
    if (n == null) return { ok: false, field: k };
    out[k] = n;
  }
  out.rest_dow = [...new Set(f.rest_dow.filter((d) => isInt(d) && d >= 1 && d <= 7))].sort((a, b) => a - b);
  return { ok: true, value: { ...(isEnabled(current) ? current : {}), ...out } };
}
