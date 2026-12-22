// OWNER: Member 2 — pure builders of what each answer writes (contract §4 and §5). The hook only saves these payloads.
import type { PrayerKey } from '@/shared/constants/phase4';
import type { CalEvent } from '@/shared/types/entities';
import { hhmmOn } from '@/shared/lib/time';
import { PRAYER_BLOCK_TITLES } from '../strings.prayer';
import type { OccurrenceAction } from '../occurrenceUi';
import type { FieldDetail } from './fieldItems';
import { blockAnswer, type BlockAnswerKind, type EndChoice } from './fieldLogic';
import { stableId } from './uuid';

export const SKIPPED_KEEP_DAYS = 14;
export interface EndSpec { choice: EndChoice; at?: string }   // at = 'HH:MM' on the block's date

const pad = (n: number) => String(n).padStart(2, '0');
const hhmmOf = (min: number) => { const m = Math.min(1439, Math.max(0, min)); return `${pad(Math.floor(m / 60))}:${pad(m % 60)}`; };
const parseHHMM = (t: string | undefined): number | null => {
  const m = /^([01]?\d|2[0-3]):([0-5]\d)$/.exec((t ?? '').trim());
  return m ? Number(m[1]) * 60 + Number(m[2]) : null;
};

export interface BlockWrites {
  /** For `runOccurrence`: done with the real times (planned) or skipped (other / outside). */
  action: OccurrenceAction;
  /** ONE activity covering the real interval; null when the answer is «planned» or the interval is empty. `id` is stable per question. */
  activity: { id: string; startedAt: string; minutes: number } | null;
  /** The activity written by an earlier answer to the same question (to be removed when the answer changes to «planned»). */
  staleActivityId: string;
}

export function planBlockWrites(d: Extract<FieldDetail, { type: 'block' }>, answer: BlockAnswerKind, end: EndSpec, now: Date): BlockWrites | null {
  const mid = hhmmOn(d.dateISO, '00:00');
  const rel = (x: Date) => Math.round((x.getTime() - mid.getTime()) / 60000);
  const at = end.choice === 'at' ? parseHHMM(end.at) : null;
  if (end.choice === 'at' && at === null) return null;
  const res = blockAnswer({ answer, planned_start: rel(d.start), planned_end: rel(d.end), now: rel(now), end_choice: end.choice, at_end: at });
  const id = stableId(`${d.routineId}:${d.dateISO}|activity`);
  if (answer === 'planned') {
    return { action: { type: 'editTimes', start: hhmmOf(res.event.actual_start ?? rel(d.start)), end: hhmmOf(res.event.actual_end ?? rel(d.end)) }, activity: null, staleActivityId: id };
  }
  return {
    action: { type: 'skip' },
    activity: res.activity ? { id, startedAt: new Date(mid.getTime() + res.activity.start * 60000).toISOString(), minutes: res.activity.duration_min } : null,
    staleActivityId: id,
  };
}

// ---- prayer ----
export type DepartChoice = { kind: 'now' } | { kind: 'before'; minutes: number } | { kind: 'at'; hhmm: string } | { kind: 'home' };
/** The departure instant, or null for «prayed at home» / an unreadable time. */
export function departureTime(c: DepartChoice, now: Date, todayISO: string): Date | null {
  if (c.kind === 'now') return now;
  if (c.kind === 'before') return new Date(now.getTime() - c.minutes * 60000);
  if (c.kind === 'at') { const m = parseHHMM(c.hhmm); return m === null ? null : hhmmOn(todayISO, hhmmOf(m)); }
  return null;
}

/** The explicit prayer event: the SAME planned start/end as the generated block, so it replaces it without moving anything. */
export function prayerEventPayload(
  d: Extract<FieldDetail, { type: 'prayer' }>, todayISO: string,
  w: { departAt: Date | null; doneAt: Date | null; home: boolean },
): Partial<CalEvent> & { id: string } {
  const ref = `${todayISO}:${d.prayer}`;
  const existing = d.event;
  return {
    id: existing?.id ?? stableId(`${ref}|event`),
    title: existing?.title ?? PRAYER_BLOCK_TITLES[d.prayer as PrayerKey],
    kind: 'prayer', starts_at: d.plannedStart.toISOString(), ends_at: d.plannedEnd.toISOString(),
    status: w.home || w.doneAt ? 'done' : 'planned',
    place_id: existing?.place_id ?? null, routine_id: null, notes: existing?.notes ?? null, is_exception: false,
    actual_start_at: w.home ? null : (w.departAt ?? (existing?.actual_start_at ? new Date(existing.actual_start_at) : null))?.toISOString() ?? null,
    actual_end_at: w.doneAt ? w.doneAt.toISOString() : null,
    from_place_id: null, to_place_id: null,
  };
}

// ---- wake ----
const MAX_NIGHT_MIN = 16 * 60;
/** `sleep_start` = the planned bedtime of the previous night, else `sleep_end - 480`. */
export function sleepWindow(wakeAt: Date, plannedBedtime: Date | null): { sleep_start: string; sleep_end: string } {
  const gap = plannedBedtime ? (wakeAt.getTime() - plannedBedtime.getTime()) / 60000 : -1;
  const start = plannedBedtime && gap > 0 && gap <= MAX_NIGHT_MIN ? plannedBedtime : new Date(wakeAt.getTime() - 480 * 60000);
  return { sleep_start: start.toISOString(), sleep_end: wakeAt.toISOString() };
}
export const wakeTime = (hhmm: string, todayISO: string): Date | null => { const m = parseHHMM(hhmm); return m === null ? null : hhmmOn(todayISO, hhmmOf(m)); };

// ---- skipped questions (user_settings.field_state.skipped) ----
export function withSkipped(fieldState: Record<string, unknown> | null | undefined, ref: string, now: Date): Record<string, unknown> {
  const state = { ...(fieldState ?? {}) };
  const prev = (state.skipped && typeof state.skipped === 'object' && !Array.isArray(state.skipped) ? state.skipped : {}) as Record<string, unknown>;
  const cutoff = now.getTime() - SKIPPED_KEEP_DAYS * 86400000;
  const kept: Record<string, string> = {};
  for (const [k, v] of Object.entries(prev)) if (typeof v === 'string' && Date.parse(v) >= cutoff) kept[k] = v;
  kept[ref] = now.toISOString();
  return { ...state, skipped: kept };
}
export const skippedRefs = (fieldState: Record<string, unknown> | null | undefined): string[] => {
  const s = fieldState?.skipped;
  return s && typeof s === 'object' && !Array.isArray(s) ? Object.keys(s) : [];
};
