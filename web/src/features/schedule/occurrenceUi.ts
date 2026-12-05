// OWNER: Member 2 (half B2) — thin, pure glue between the Today page and the §4 engine functions (engine/occurrence.ts).
// No scheduling maths here: every number comes from `engine/phase3`.
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import type { EventStatus } from '@/shared/types/enums';
import {
  buildDayOnlyEvent, buildEditedTimesEvent, buildFinishNowEvent, buildSkipEvent, findOccurrence, type EngineBlock, type OccurrenceError, type OccurrenceResult,
} from './engine/phase3';
import { formatClock } from './format';

export type OccurrenceAction =
  | { type: 'finishNow'; now: Date }
  | { type: 'editTimes'; start: string; end: string }   // 'HH:MM' on the date; start '' = not recorded
  | { type: 'skip' }
  | { type: 'dayOnly'; start: string; end: string };

export interface OccurrenceInput {
  routine: Routine; dateISO: string; routines: Routine[]; events: CalEvent[]; prayer: PrayerDay | undefined; settings: UserSettings;
}
export type OccurrenceOutcome = OccurrenceResult | { ok: false; error: 'save_failed' };
export type OccurrenceErrorKey = OccurrenceError | 'save_failed';

/** Builds the `events` payload for one action. An existing exception/occurrence event of that date is UPDATED (its id is passed), never duplicated. */
export function runOccurrence(inp: OccurrenceInput, action: OccurrenceAction): OccurrenceResult {
  const existing = findOccurrence(inp.events, inp.routine.id, inp.dateISO) ?? null;
  const c = { routine: inp.routine, dateISO: inp.dateISO, routines: inp.routines, prayer: inp.prayer, settings: inp.settings, existing };
  switch (action.type) {
    case 'finishNow': return buildFinishNowEvent({ ...c, now: action.now });
    case 'editTimes': return buildEditedTimesEvent({ ...c, start: action.start.trim() || null, end: action.end.trim() });
    case 'skip': return buildSkipEvent(c);
    case 'dayOnly': return buildDayOnlyEvent({ ...c, start: action.start.trim(), end: action.end.trim() });
  }
}

export interface AvailableActions { finishNow: boolean; editTimes: boolean; skip: boolean; dayOnly: boolean }

/**
 * Which buttons a routine block offers. «انتهيت الآن» only on today; real times for today and past days;
 * skipping / changing the plan only while the occurrence is not already done. ISO dates compare lexicographically.
 */
export function availableActions(dateISO: string, todayISO: string, status: EventStatus | undefined): AvailableActions {
  const done = status === 'done';
  return { finishNow: dateISO === todayISO && !done, editTimes: dateISO <= todayISO, skip: !done, dayOnly: !done };
}

/** 'HH:MM' prefill for the two modals: the baseline plan (not the learned average), or the recorded actual times when there are some. */
export function defaultTimes(b: Pick<EngineBlock, 'start' | 'end' | 'plannedEnd' | 'isActual'>): { start: string; end: string } {
  return { start: formatClock(b.start), end: formatClock(b.isActual ? b.end : b.plannedEnd ?? b.end) };
}
