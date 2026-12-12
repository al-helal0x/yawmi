// OWNER: Member 2 (half A) — Phase 3 engine types. The seam between the engine and the Phase 3 UI (half B).
// Pure types only. Contract: contracts/phase3_routines.md.
import type { ResolvedBlock } from '@/shared/types/engine';
import type { CalEvent, Routine } from '@/shared/types/entities';
import type { BlockKind } from '@/shared/types/enums';

/** A `ResolvedBlock` plus what Phase 3 needs. Still assignable to `ResolvedBlock`, so old consumers are unaffected. */
export interface EngineBlock extends ResolvedBlock {
  /** `routine.margin_min` (null = use `settings.trip_margin_min`). Only meaningful for kind 'commute' (rule M). */
  marginMin: number | null;
  /** Rule L: the baseline end (ISO) before the learned shift. Present only when a shift was applied. */
  plannedEnd?: string;
  /** Rule L: minutes added to the baseline end (never 0 when present). */
  learnedShiftMin?: number;
  /** True when the block comes from an event that carries actual_start_at / actual_end_at. */
  isActual?: boolean;
  /** Rule P: set on generated prayer blocks only (never stored). */
  source?: 'generated';
  prayer?: import('@/shared/constants/phase4').PrayerKey;
}

export interface ResolveOptions {
  /** `false` = baseline plan: ignore rule L (learned shift). Default true. Used to build the §4 occurrence event. */
  learn?: boolean;
}

/** Keys allowed inside `routines.day_overrides[w]` (contract §2). `active` is read, never merged. */
export const DAY_OVERRIDE_KEYS = [
  'title', 'start_mode', 'start_time', 'start_prayer', 'start_offset_min',
  'end_mode', 'end_time', 'end_prayer', 'end_offset_min', 'duration_min',
] as const;
export type DayOverrideKey = (typeof DAY_OVERRIDE_KEYS)[number];
export type DayOverride = { active?: boolean } & Partial<Pick<Routine, DayOverrideKey>>;
/** Parsed `day_overrides`: key = ISO weekday as a string "1".."7". */
export type DayOverrides = Record<string, DayOverride>;

export interface Span { start: Date; end: Date }

/** One minute-ledger result (rule A). `accounts` = block kinds + 'margin'; the balancing account is `freeMin`. */
export interface Ledger {
  accounts: Record<string, number>;
  freeMin: number;
  crumbsMin: number;
  windowMin: number;
  /** sum(accounts) + freeMin + crumbsMin === windowMin */
  balanced: boolean;
  gaps: import('@/shared/types/engine').Gap[];
  /** The margin intervals after clipping (never stored, not free time). */
  margins: { start: string; end: string; minutes: number }[];
}

/** Rule L summary for one routine on one date: the "planned 20:10, average 20:07" display. */
export interface PlanVsAverage {
  plannedStart: string;   // ISO
  plannedEnd: string;     // ISO (baseline)
  averageEnd: string;     // ISO (baseline + shift; equals plannedEnd when not applied)
  shiftMin: number;       // learned shift (may be non-zero even when not applied)
  applied: boolean;       // the shift is what the engine really uses on that date
  observations: number;   // deviations counted (outliers excluded), before the seeded 0
}

/** Row fields for a new/updated `events` row built by the engine (ids/timestamps/owner are left to the data layer). */
export type EventPayload = Omit<CalEvent, 'id' | 'user_id' | 'created_at' | 'updated_at' | 'deleted_at'> & { id?: string };

export type OccurrenceError = 'not_scheduled' | 'bad_times';
export type OccurrenceResult = { ok: true; event: EventPayload } | { ok: false; error: OccurrenceError };

export type { BlockKind };
