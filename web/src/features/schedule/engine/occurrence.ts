// OWNER: Member 2 (half A) — contract §4 (occurrence events) and the per-date exceptions of §2. Pure: no I/O, no clock reads.
// The UI (half B) only calls these and writes the returned payload with useUpsertRow('events').
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import { addMinutes, hhmmOn, toISODate } from '@/shared/lib/time';
import { resolveDay } from './resolveRoutines';
import { effectiveRoutine, routineAppliesOn } from './ruleR';
import { occurrenceDeviations, shiftApplies } from './learn';
import { LEARN_OUTLIER_MIN, learnedShift } from '@/shared/constants/phase3';
import { isoDow } from '@/shared/lib/time';
import type { EventPayload, OccurrenceResult, PlanVsAverage } from './types';

const TIME = /^([01]?\d|2[0-3]):[0-5]\d$/;

/** The routine's BASELINE plan on a date: effective fields (rule R) without any learned shift. null = it does not run that day. */
export function baselineBlock(
  routine: Routine, dateISO: string, routines: Routine[], prayer: PrayerDay | undefined, settings: UserSettings,
): { start: Date; end: Date } | null {
  // events = [] so no exception hides the routine; learn = false so no shift is applied. `routines` keeps after_previous chains intact.
  const b = resolveDay(dateISO, routines.some((r) => r.id === routine.id) ? routines : [...routines, routine], [], prayer as PrayerDay, settings, { learn: false })
    .find((x) => x.routineId === routine.id);
  return b ? { start: new Date(b.start), end: new Date(b.end) } : null;
}

/** The exception/occurrence event of a routine on a local date (so the UI can update it instead of adding a duplicate). */
export const findOccurrence = (events: CalEvent[], routineId: string, dateISO: string): CalEvent | undefined =>
  events.find((e) => !e.deleted_at && e.is_exception && e.routine_id === routineId && toISODate(new Date(e.starts_at)) === dateISO);

interface Ctx { routine: Routine; dateISO: string; routines: Routine[]; prayer: PrayerDay | undefined; settings: UserSettings; existing?: CalEvent | null }

function payload(c: Ctx, status: CalEvent['status'], start: Date, end: Date, actual: { start: Date | null; end: Date | null }): EventPayload {
  const eff = effectiveRoutine(c.routine, isoDow(hhmmOn(c.dateISO, '12:00')));
  return {
    ...(c.existing ? { id: c.existing.id } : {}),
    title: eff.title,                     // title/kind copied from the routine (effective fields)
    kind: eff.kind,
    starts_at: start.toISOString(),
    ends_at: end.toISOString(),
    status,
    place_id: c.routine.place_id,
    routine_id: c.routine.id,
    notes: c.existing?.notes ?? null,
    is_exception: true,
    anchor_prayer: null,
    anchor_offset_min: 0,
    actual_start_at: actual.start ? actual.start.toISOString() : null,
    actual_end_at: actual.end ? actual.end.toISOString() : null,
    from_place_id: c.routine.from_place_id,
    to_place_id: c.routine.to_place_id,
  };
}

const asDate = (v: Date | string): Date => (v instanceof Date ? v : new Date(v));
const validDate = (d: Date) => !Number.isNaN(d.getTime());

/**
 * §4: the user marked a routine occurrence done («انتهيت الآن» or edited real times).
 * Result: routine_id, is_exception=true, status='done', title/kind copied, starts_at/ends_at = the BASELINE plan of that date,
 * actual_* = what happened. `actual.start` may be omitted (the planned start is then displayed).
 * Errors: 'not_scheduled' (the routine does not run that date) and 'bad_times' (invalid, or the end is not after the start).
 */
export function buildOccurrenceEvent(c: Ctx & { actual: { start?: Date | string | null; end: Date | string } }): OccurrenceResult {
  const dow = isoDow(hhmmOn(c.dateISO, '12:00'));
  if (!routineAppliesOn(c.routine, dow)) return { ok: false, error: 'not_scheduled' };
  const base = baselineBlock(c.routine, c.dateISO, c.routines, c.prayer, c.settings);
  if (!base) return { ok: false, error: 'not_scheduled' };
  const aEnd = asDate(c.actual.end);
  const aStart = c.actual.start ? asDate(c.actual.start) : null;
  if (!validDate(aEnd) || (aStart && !validDate(aStart))) return { ok: false, error: 'bad_times' };
  if (aEnd.getTime() <= (aStart ?? base.start).getTime()) return { ok: false, error: 'bad_times' };
  return { ok: true, event: payload(c, 'done', base.start, base.end, { start: aStart, end: aEnd }) };
}

/** «انتهيت الآن»: the actual end is `now` (passed in, so this stays pure); the actual start is left unset. */
export const buildFinishNowEvent = (c: Ctx & { now: Date }): OccurrenceResult =>
  buildOccurrenceEvent({ ...c, actual: { start: null, end: c.now } });

/** Real times typed as 'HH:MM' on `dateISO`. An end at or before the start rolls to the next day (crossing midnight). */
export function buildEditedTimesEvent(c: Ctx & { start?: string | null; end: string }): OccurrenceResult {
  if (!TIME.test(c.end) || (c.start && !TIME.test(c.start))) return { ok: false, error: 'bad_times' };
  const pad = (t: string) => t.padStart(5, '0');
  const start = c.start ? hhmmOn(c.dateISO, pad(c.start)) : null;
  const dow = isoDow(hhmmOn(c.dateISO, '12:00'));
  const base = routineAppliesOn(c.routine, dow) ? baselineBlock(c.routine, c.dateISO, c.routines, c.prayer, c.settings) : null;
  let end = hhmmOn(c.dateISO, pad(c.end));
  const ref = start ?? base?.start ?? null;
  if (ref && end.getTime() <= ref.getTime()) end = addMinutes(end, 24 * 60);
  return buildOccurrenceEvent({ ...c, actual: { start, end } });
}

/** «إلغاء هذا اليوم»: a skipped exception on that date (baseline times). The routine itself is untouched. */
export function buildSkipEvent(c: Ctx): OccurrenceResult {
  const dow = isoDow(hhmmOn(c.dateISO, '12:00'));
  const base = routineAppliesOn(c.routine, dow) ? baselineBlock(c.routine, c.dateISO, c.routines, c.prayer, c.settings) : null;
  if (!base) return { ok: false, error: 'not_scheduled' };
  return { ok: true, event: payload(c, 'skipped', base.start, base.end, { start: null, end: null }) };
}

/** «تعديل هذا اليوم فقط»: a planned exception with other times ('HH:MM' on that date; end <= start rolls to the next day). */
export function buildDayOnlyEvent(c: Ctx & { start: string; end: string }): OccurrenceResult {
  if (!TIME.test(c.start) || !TIME.test(c.end)) return { ok: false, error: 'bad_times' };
  const dow = isoDow(hhmmOn(c.dateISO, '12:00'));
  if (!routineAppliesOn(c.routine, dow)) return { ok: false, error: 'not_scheduled' };
  const s = hhmmOn(c.dateISO, c.start.padStart(5, '0'));
  let e = hhmmOn(c.dateISO, c.end.padStart(5, '0'));
  if (e.getTime() === s.getTime()) return { ok: false, error: 'bad_times' };
  if (e.getTime() < s.getTime()) e = addMinutes(e, 24 * 60);
  return { ok: true, event: payload(c, 'planned', s, e, { start: null, end: null }) };
}

/**
 * The "planned 20:10, average 20:07" display (§4): baseline plan, learned shift, and whether the engine really applies it on that date.
 * null when the routine does not run on that date.
 */
export function planVsAverage(
  routine: Routine, dateISO: string, routines: Routine[], events: CalEvent[], prayer: PrayerDay | undefined, settings: UserSettings,
): PlanVsAverage | null {
  const base = baselineBlock(routine, dateISO, routines, prayer, settings);
  if (!base) return null;
  const dow = isoDow(hhmmOn(dateISO, '12:00'));
  const devs = occurrenceDeviations(routine.id, dow, events.filter((e) => !e.deleted_at));
  const shiftMin = learnedShift(devs);
  const applied = shiftApplies(effectiveRoutine(routine, dow).learn !== false, shiftMin, base.start.getTime(), base.end.getTime());
  return {
    plannedStart: base.start.toISOString(),
    plannedEnd: base.end.toISOString(),
    averageEnd: (applied ? addMinutes(base.end, shiftMin) : base.end).toISOString(),
    shiftMin,
    applied,
    observations: devs.filter((d) => Math.abs(d) <= LEARN_OUTLIER_MIN).length,
  };
}
