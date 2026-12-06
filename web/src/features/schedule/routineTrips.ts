// OWNER: Member 2 — pure logic of the «الرحلات» section of RoutineForm (contract §3b rule T + §3 rule P). No I/O, unit-tested.
// A routine's trips are two ordinary `commute` routines glued to it (`anchor_routine_id` + `anchor_side`); they are edited inside the
// main routine's form, listed nested under it, and deleted with it. The engine (resolveDay) derives their times from the anchor.
import type { Routine, Trip } from '@/shared/types/entities';
import { LEARN_WINDOW } from '@/shared/constants/phase3';
import { dayOverrideOf, writeDayOverride, type DayOverrides } from './engine/phase3';

export type LegSide = 'before' | 'after';
/** `before` = «ذهاب» (ends where the routine starts), `after` = «عودة» (starts where the routine ends). */
export const LEG_SIDES: readonly LegSide[] = ['before', 'after'];

export const isLeg = (r: Pick<Routine, 'anchor_routine_id'>): boolean => !!r.anchor_routine_id;
/** The routines to list on their own (legs are shown nested inside their anchor's card, never as separate entities). */
export const withoutLegs = <T extends Pick<Routine, 'anchor_routine_id'>>(all: T[]): T[] => all.filter((r) => !isLeg(r));

/** The live (not deleted) legs of a routine: at most one per side (the newest wins if data ever holds duplicates). */
export function legsOf(all: Routine[], anchorId: string): Partial<Record<LegSide, Routine>> {
  const out: Partial<Record<LegSide, Routine>> = {};
  const legs = all
    .filter((r) => !r.deleted_at && r.anchor_routine_id === anchorId && (r.anchor_side === 'before' || r.anchor_side === 'after'))
    .sort((a, b) => a.created_at.localeCompare(b.created_at));
  for (const l of legs) out[l.anchor_side as LegSide] = l;
  return out;
}
/** Every live leg of a routine (all rows, so duplicates are deleted with it too): what deleting the main routine must soft-delete. */
export const legIdsOf = (all: Routine[], anchorId: string): string[] => all.filter((r) => !r.deleted_at && r.anchor_routine_id === anchorId).map((r) => r.id);

/** Planned duration of a commute routine: duration_min, else fixed end − fixed start; null when it cannot be known. */
export function legDurationMin(r: Pick<Routine, 'duration_min' | 'start_mode' | 'start_time' | 'end_mode' | 'end_time'>): number | null {
  if (r.duration_min != null && r.duration_min > 0) return r.duration_min;
  const hm = (v: string | null) => { const x = /^(\d{1,2}):(\d{2})/.exec(v ?? ''); return x ? Number(x[1]) * 60 + Number(x[2]) : null; };
  if (r.start_mode === 'fixed' && r.end_mode === 'fixed') {
    const a = hm(r.start_time), b = hm(r.end_time);
    if (a != null && b != null && b > a) return b - a;
  }
  return null;
}

const tripMin = (t: Pick<Trip, 'duration_min' | 'started_at' | 'ended_at'>): number | null => {
  if (t.duration_min != null) return t.duration_min;
  if (!t.ended_at) return null;
  const m = Math.round((new Date(t.ended_at).getTime() - new Date(t.started_at).getTime()) / 60000);
  return Number.isFinite(m) && m >= 0 ? m : null;
};

/**
 * Rule P (contract §3): the duration prefilled for a trip from A to B.
 * values = [duration of the matching commute routine, only while the window (LEARN_WINDOW = 8) has room] + the durations of the last 8 recorded
 * `trips` of that (from → to) pair, oldest first. prefill = floor((2S+n)/(2n)) (round half UP). null = nothing known, no prefill.
 * `ignoreRoutineIds`: the routine being edited and its own legs must not feed their own prefill.
 * (Same maths as places/tripStats.prefillDuration — duplicated on purpose: a feature never imports from another member's feature.)
 */
export function prefillTripMinutes(
  fromId: string | null, toId: string | null, routines: Routine[], trips: Trip[], ignoreRoutineIds: string[] = [],
): number | null {
  if (!fromId || !toId || fromId === toId) return null;
  const recent = trips
    .filter((t) => !t.deleted_at && t.from_place_id === fromId && t.to_place_id === toId)
    .map((t) => ({ at: t.started_at, m: tripMin(t) }))
    .filter((x): x is { at: string; m: number } => x.m != null && x.m > 0)
    .sort((a, b) => a.at.localeCompare(b.at))
    .map((x) => x.m)
    .slice(-LEARN_WINDOW);
  const routine = routines
    .filter((r) => !r.deleted_at && r.active && r.kind === 'commute' && r.from_place_id === fromId && r.to_place_id === toId && !ignoreRoutineIds.includes(r.id)
      && !(r.anchor_routine_id && ignoreRoutineIds.includes(r.anchor_routine_id)))
    .sort((a, b) => a.sort_order - b.sort_order)
    .map(legDurationMin).find((m) => m != null) ?? null;
  const vals = recent.length < LEARN_WINDOW && routine != null ? [routine, ...recent] : recent;
  if (!vals.length) return null;
  const n = vals.length, S = vals.reduce((a, b) => a + b, 0);
  return Math.floor((2 * S + n) / (2 * n));
}

// ---- draft (what the form edits) ----
export interface LegDraft {
  enabled: boolean;
  /** The OTHER end of the trip: where the owner comes from (before) / goes back to (after). The routine's own place is the other end. */
  place_id: string;
  duration: string;
  /** The owner typed a duration: the rule-P prefill must not overwrite it any more. */
  durationTouched: boolean;
  /** Optional per-leg margin override (empty = settings), minutes. */
  margin: string;
}
export type TripsDraft = Record<LegSide, LegDraft>;
export type TripsErrors = Partial<Record<`${LegSide}_${'place' | 'duration' | 'margin'}`, string>>;

export const emptyLegDraft = (): LegDraft => ({ enabled: false, place_id: '', duration: '', durationTouched: false, margin: '' });
export const emptyTripsDraft = (): TripsDraft => ({ before: emptyLegDraft(), after: emptyLegDraft() });

export function legDraftFromRow(l: Routine, side: LegSide): LegDraft {
  return {
    enabled: true,
    place_id: (side === 'before' ? l.from_place_id : l.to_place_id) ?? '',
    duration: l.duration_min != null ? String(l.duration_min) : '',
    durationTouched: true,
    margin: l.margin_min != null ? String(l.margin_min) : '',
  };
}
export function tripsDraftFromRows(all: Routine[], anchorId: string | undefined): TripsDraft {
  const d = emptyTripsDraft();
  if (!anchorId) return d;
  const legs = legsOf(all, anchorId);
  for (const s of LEG_SIDES) if (legs[s]) d[s] = legDraftFromRow(legs[s]!, s);
  return d;
}

const intIn = (s: string, lo: number, hi: number): number | null => (/^\d+$/.test(s.trim()) && Number(s) >= lo && Number(s) <= hi ? Number(s) : null);
export const TRIP_MAX_MIN = 24 * 60;
export const TRIP_MARGIN_MAX_MIN = 60;

/** Errors only for the legs that are switched on. `routinePlaceId` = the main routine's place (a trip needs two different ends). */
export function validateTrips(t: TripsDraft, routinePlaceId: string): TripsErrors {
  const e: TripsErrors = {};
  for (const s of LEG_SIDES) {
    const l = t[s];
    if (!l.enabled) continue;
    if (!routinePlaceId) e[`${s}_place`] = 'no_routine_place';
    else if (!l.place_id) e[`${s}_place`] = 'no_place';
    else if (l.place_id === routinePlaceId) e[`${s}_place`] = 'same_place';
    if (intIn(l.duration, 1, TRIP_MAX_MIN) === null) e[`${s}_duration`] = 'bad_duration';
    if (l.margin.trim() !== '' && intIn(l.margin, 0, TRIP_MARGIN_MAX_MIN) === null) e[`${s}_margin`] = 'bad_margin';
  }
  return e;
}

/** The title the engine and the day view show: «رحلة: البيت ← الجامعة». */
export const legTitle = (fromName: string, toName: string): string => `رحلة: ${fromName} ← ${toName}`;

export interface LegPayloadContext {
  anchorId: string; anchorTitle: string; anchorPlaceId: string; anchorDay: number; anchorSortOrder: number;
  /** place id → name; unknown ids fall back to the routine title for the routine's end. */
  placeName: (id: string) => string | undefined;
  /** Existing row of this leg (keeps its `day_overrides` and `color`); omit for a new one. */
  current?: Pick<Routine, 'day_overrides' | 'color'>;
}
/**
 * Row fields of ONE leg (rule T): kind 'commute', start_mode 'after_previous', end_mode 'duration', own from/to places, anchor link.
 * `days_mask` is left null (the anchor decides the days), `learn` false (learning is of the main routine's finish time).
 */
export function legPayload(side: LegSide, l: LegDraft, c: LegPayloadContext) {
  const mine = c.placeName(c.anchorPlaceId) ?? c.anchorTitle;
  const other = c.placeName(l.place_id) ?? '';
  const from = side === 'before' ? l.place_id : c.anchorPlaceId;
  const to = side === 'before' ? c.anchorPlaceId : l.place_id;
  return {
    title: side === 'before' ? legTitle(other, mine) : legTitle(mine, other),
    kind: 'commute' as const,
    day_of_week: c.anchorDay,
    days_mask: null,
    day_overrides: c.current?.day_overrides ?? {},
    sort_order: c.anchorSortOrder,
    start_mode: 'after_previous' as const, start_time: null, start_prayer: null, start_offset_min: 0,
    end_mode: 'duration' as const, end_time: null, end_prayer: null, end_offset_min: 0,
    duration_min: Number(l.duration),
    place_id: null, companion_goal_id: null, color: c.current?.color ?? null,
    active: true, learn: false,
    margin_min: l.margin.trim() !== '' ? Number(l.margin) : null,
    from_place_id: from, to_place_id: to,
    anchor_routine_id: c.anchorId, anchor_side: side,
  };
}

// ---- "this weekday only" for the legs: only `active` and `duration_min` are honoured in a leg's own day_overrides ----
export interface LegDayDraft { noTripToday: boolean; duration: string }
export interface LegsDayDraft { before: LegDayDraft; after: LegDayDraft }

/** Initial values of the weekday-only controls from the legs' stored overrides. */
export function legsDayDraft(all: Routine[], anchorId: string, dow: number): LegsDayDraft {
  const legs = legsOf(all, anchorId);
  const of = (s: LegSide): LegDayDraft => {
    const o = legs[s] ? dayOverrideOf(legs[s]!, dow) : null;
    return { noTripToday: o?.active === false, duration: o?.duration_min != null ? String(o.duration_min) : '' };
  };
  return { before: of('before'), after: of('after') };
}

export const validateLegsDay = (d: LegsDayDraft): Partial<Record<`${LegSide}_duration`, string>> => {
  const e: Partial<Record<`${LegSide}_duration`, string>> = {};
  for (const s of LEG_SIDES) if (d[s].duration.trim() !== '' && intIn(d[s].duration, 1, TRIP_MAX_MIN) === null) e[`${s}_duration`] = 'bad_duration';
  return e;
}

/**
 * The `day_overrides` to store on one leg for weekday `dow`. «لا رحلة عودة اليوم» → `active:false`; «مدة مختلفة اليوم» → `duration_min`
 * (omitted when empty or equal to the leg's base duration, so editing back clears it). Other keys of that weekday's override are untouched.
 */
export function legDayOverrides(leg: Pick<Routine, 'day_overrides' | 'duration_min'>, dow: number, d: LegDayDraft): DayOverrides {
  const dur = d.duration.trim() === '' ? undefined : Number(d.duration);
  return writeDayOverride(leg.day_overrides, dow, {
    active: d.noTripToday ? false : undefined,
    duration_min: dur !== undefined && dur !== leg.duration_min ? dur : undefined,
  });
}

/**
 * Copy-day: the leg row to create next to a COPY of its anchor. The copy is a single-day routine, so the leg takes the duration it has on the
 * source weekday (override merged); null when the leg is paused on that weekday (nothing to copy).
 */
export function legCopyPayload(leg: Routine, fromDay: number, targetDay: number, newAnchorId: string, sortOrder: number) {
  const o = dayOverrideOf(leg, fromDay);
  if (!leg.active || o?.active === false) return null;
  return {
    title: leg.title, kind: 'commute' as const, day_of_week: targetDay, days_mask: null, day_overrides: {}, sort_order: sortOrder,
    start_mode: 'after_previous' as const, start_time: null, start_prayer: null, start_offset_min: 0,
    end_mode: 'duration' as const, end_time: null, end_prayer: null, end_offset_min: 0,
    duration_min: o?.duration_min ?? leg.duration_min, place_id: null, companion_goal_id: null, color: leg.color, active: true, learn: false,
    margin_min: leg.margin_min ?? null, from_place_id: leg.from_place_id, to_place_id: leg.to_place_id,
    anchor_routine_id: newAnchorId, anchor_side: leg.anchor_side as LegSide,
  };
}

/** Writable `routines` columns (no user_id / timestamps). */
export const ROUTINE_FIELDS = [
  'title', 'kind', 'day_of_week', 'sort_order', 'start_mode', 'start_time', 'start_prayer', 'start_offset_min', 'end_mode', 'end_time', 'end_prayer', 'end_offset_min',
  'duration_min', 'place_id', 'companion_goal_id', 'color', 'active', 'days_mask', 'day_overrides', 'from_place_id', 'to_place_id', 'margin_min', 'learn',
  'anchor_routine_id', 'anchor_side',
] as const;
/** The COMPLETE row to upsert for an existing routine with some fields changed — never a partial row (NOT NULL columns like `title` have no default). */
export function routineRow(r: Routine, patch: Partial<Pick<Routine, (typeof ROUTINE_FIELDS)[number]>> = {}) {
  const out: Record<string, unknown> = { id: r.id };
  for (const k of ROUTINE_FIELDS) out[k] = (r as unknown as Record<string, unknown>)[k] ?? null;
  return { ...out, ...patch } as { id: string } & Record<string, unknown>;
}
