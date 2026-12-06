// OWNER: Member 2 (half A) — rule R: ONE routine over many weekdays, with per-weekday overrides.
// Contract: contracts/phase3_routines.md §2. Pure.
import type { Routine } from '@/shared/types/entities';
import { ALL_DAYS_MASK, daysToMask, maskToDays, routineRunsOn } from '@/shared/constants/phase3';
import { DAY_OVERRIDE_KEYS, type DayOverride, type DayOverrides } from './types';

const isObj = (v: unknown): v is Record<string, unknown> => !!v && typeof v === 'object' && !Array.isArray(v);

/** Tolerant parse of `day_overrides` (jsonb): anything that is not an object of objects yields {}. */
export function parseDayOverrides(raw: unknown): DayOverrides {
  const src = typeof raw === 'string' ? safeJson(raw) : raw;
  if (!isObj(src)) return {};
  const out: DayOverrides = {};
  for (const [k, v] of Object.entries(src)) if (/^[1-7]$/.test(k) && isObj(v)) out[k] = v as DayOverride;
  return out;
}
function safeJson(s: string): unknown { try { return JSON.parse(s); } catch { return null; } }

/** The override object of a weekday, or null. */
export const dayOverrideOf = (r: Pick<Routine, 'day_overrides'>, dow: number): DayOverride | null =>
  parseDayOverrides(r.day_overrides)[String(dow)] ?? null;

/** Weekdays the routine runs on (ISO 1..7): the mask, or the legacy single `day_of_week` when the mask is null/0. */
export const routineDays = (r: Pick<Routine, 'days_mask' | 'day_of_week'>): number[] =>
  r.days_mask ? maskToDays(r.days_mask) : [r.day_of_week];

/** Does the routine run on ISO weekday `dow`? (rule R; ignores `deleted_at` — callers decide) */
export function routineAppliesOn(r: Pick<Routine, 'active' | 'days_mask' | 'day_of_week' | 'day_overrides'> & Partial<Pick<Routine, 'anchor_routine_id'>>, dow: number): boolean {
  if (!r.active) return false;
  // Rule T (§3b): a trip leg has no weekday set of its own — the anchor decides (resolveDay checks the anchor); only `active` and its override matter here.
  if (!r.anchor_routine_id && !routineRunsOn(r.days_mask, r.day_of_week, dow)) return false;
  return dayOverrideOf(r, dow)?.active !== false;
}

/** Effective fields on `dow` = routine fields shallow-merged with `day_overrides[dow]` (only the allowed keys; `active` is not merged). */
export function effectiveRoutine(r: Routine, dow: number): Routine {
  const o = dayOverrideOf(r, dow);
  if (!o) return r;
  const e: Routine = { ...r };
  for (const k of DAY_OVERRIDE_KEYS) if (o[k] !== undefined) (e as unknown as Record<string, unknown>)[k] = o[k];
  return e;
}

export const hasDayOverride = (r: Pick<Routine, 'day_overrides'>, dow: number): boolean => dayOverrideOf(r, dow) !== null;

/** Write `patch` into `day_overrides[dow]` ("this weekday only"). Unknown keys are dropped; an empty result removes the entry. Returns a new object. */
export function writeDayOverride(raw: unknown, dow: number, patch: DayOverride): DayOverrides {
  const all = parseDayOverrides(raw);
  const cur: Record<string, unknown> = { ...(all[String(dow)] ?? {}) };
  for (const k of ['active', ...DAY_OVERRIDE_KEYS] as const) {
    if (!(k in patch)) continue;
    const v = (patch as Record<string, unknown>)[k];
    if (v === undefined) delete cur[k]; else cur[k] = v;
  }
  const next = { ...all };
  if (Object.keys(cur).length === 0) delete next[String(dow)]; else next[String(dow)] = cur as DayOverride;
  return next;
}

/** Remove the override of one weekday ("back to the routine's base fields for that day"). */
export function clearDayOverride(raw: unknown, dow: number): DayOverrides {
  const all = parseDayOverrides(raw);
  delete all[String(dow)];
  return all;
}

export interface DaysChange { days_mask: number; day_of_week: number; day_overrides: DayOverrides }

/**
 * The weekday buttons: sets the mask (ISO bit = isoDow-1), `day_of_week` = the lowest selected day (stays NOT NULL for old readers),
 * and drops the overrides of unticked days (contract §2). Returns null for an empty selection (a routine must run on at least one day).
 */
export function setRoutineDays(r: Pick<Routine, 'day_overrides'>, days: number[]): DaysChange | null {
  const clean = [...new Set(days.filter((d) => Number.isInteger(d) && d >= 1 && d <= 7))].sort((a, b) => a - b);
  if (clean.length === 0) return null;
  const keep = new Set(clean.map(String));
  const all = parseDayOverrides(r.day_overrides);
  const day_overrides: DayOverrides = {};
  for (const [k, v] of Object.entries(all)) if (keep.has(k)) day_overrides[k] = v;
  return { days_mask: daysToMask(clean), day_of_week: clean[0], day_overrides };
}

export { ALL_DAYS_MASK };
