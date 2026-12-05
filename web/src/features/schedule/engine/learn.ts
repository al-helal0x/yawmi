// OWNER: Member 2 (half A) — rule L: the finish time learned from actual finishes. Contract §4. Pure.
import type { CalEvent } from '@/shared/types/entities';
import { LEARN_OUTLIER_MIN, learnedShift } from '@/shared/constants/phase3';
import { isoDow, toISODate } from '@/shared/lib/time';

/** Minimum length (minutes) a learned end must keep after the start. */
export const LEARN_MIN_LENGTH_MIN = 5;

const ms = (iso: string) => Date.parse(iso);

/**
 * deviation = actual_end_at - ends_at (minutes, negative = early) over the `done` occurrence events of
 * (routine, ISO weekday), not deleted, oldest first (by starts_at). Learning key = (routine, ISO weekday).
 * Outliers are NOT removed here; `learnedShift` ignores |deviation| > 90.
 */
export function occurrenceDeviations(routineId: string, dow: number, events: CalEvent[]): number[] {
  const obs: { t: number; i: number; dev: number }[] = [];
  events.forEach((e, i) => {
    if (e.routine_id !== routineId || !e.is_exception || e.status !== 'done' || !e.actual_end_at || e.deleted_at) return;
    const start = ms(e.starts_at), end = ms(e.ends_at), act = ms(e.actual_end_at);
    if (![start, end, act].every(Number.isFinite)) return;
    if (isoDow(new Date(start)) !== dow) return;
    obs.push({ t: start, i, dev: Math.round((act - end) / 60000) });
  });
  return obs.sort((a, b) => a.t - b.t || a.i - b.i).map((o) => o.dev);
}

/** Shift (minutes) the engine would add to the end of `routineId` on ISO weekday `dow`. */
export const shiftFor = (routineId: string, dow: number, events: CalEvent[]): number =>
  learnedShift(occurrenceDeviations(routineId, dow, events));

/** Number of deviations that count (outliers excluded). */
export const countObservations = (routineId: string, dow: number, events: CalEvent[]): number =>
  occurrenceDeviations(routineId, dow, events).filter((d) => Math.abs(d) <= LEARN_OUTLIER_MIN).length;

/** Is the shift applied? learn on, shift != 0 and the end stays at least 5 min after the start. */
export const shiftApplies = (learn: boolean, shift: number, startMs: number, endMs: number): boolean =>
  learn && shift !== 0 && endMs + shift * 60000 >= startMs + LEARN_MIN_LENGTH_MIN * 60000;

/** Local ISO weekday of an ISO timestamp (helper for callers grouping events). */
export const eventIsoDow = (iso: string): number => isoDow(new Date(iso));
export const eventLocalDate = (iso: string): string => toISODate(new Date(iso));
