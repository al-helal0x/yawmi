// Phase 3 shared constants + pure helpers. Owner: Manager (contracts/phase3_routines.md). Do not edit.
// Weekday numbering is ISO: Monday=1 .. Sunday=7. days_mask bit = isoDow - 1 (Mon=1, Tue=2, Wed=4 ... Sun=64).
export const DEFAULT_TRIP_MARGIN_MIN = 15; // user_settings.trip_margin_min default
export const LEARN_WINDOW = 8; // number of observations the learned shift averages over
export const LEARN_OUTLIER_MIN = 90; // |deviation| above this is ignored (strike day, cancelled class...)
export const ALL_DAYS_MASK = 127;

export function daysToMask(days: number[]): number {
  return days.reduce((m, d) => (d >= 1 && d <= 7 ? m | (1 << (d - 1)) : m), 0);
}

export function maskToDays(mask: number): number[] {
  return [1, 2, 3, 4, 5, 6, 7].filter((d) => (mask & (1 << (d - 1))) !== 0);
}

/** Does the routine's weekday set include `isoDow`? A null/0 mask falls back to the legacy single `day_of_week`. */
export function routineRunsOn(mask: number | null | undefined, legacyDayOfWeek: number, isoDow: number): boolean {
  return mask ? (mask & (1 << (isoDow - 1))) !== 0 : legacyDayOfWeek === isoDow;
}

/** Rule L: shift (minutes, integer) of a routine's finish time learned from past actual finishes.
 * `deviations` = actual_end - planned ends_at for the same routine and ISO weekday, oldest first.
 * The plan counts as a first observation (value 0) while the window has room; rounds half UP. */
export function learnedShift(deviations: number[]): number {
  const d = deviations.filter((x) => Math.abs(x) <= LEARN_OUTLIER_MIN);
  const vals = d.length >= LEARN_WINDOW ? d.slice(-LEARN_WINDOW) : [0, ...d];
  const n = vals.length;
  const s = vals.reduce((a, b) => a + b, 0);
  return Math.floor((2 * s + n) / (2 * n));
}
