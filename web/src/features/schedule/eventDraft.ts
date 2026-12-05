// OWNER: Member 2 — pure logic behind EventForm, unit-tested.
import type { CalEvent, PrayerDay } from '@/shared/types/entities';
import type { ResolvedBlock } from '@/shared/types/engine';
import type { BlockKind, EventStatus, PrayerName } from '@/shared/types/enums';
import { addMinutes, hhmmOn, toISODate } from '@/shared/lib/time';
import { formatClock } from './format';
import { isValidISODate } from './dates';
import { anchoredTimes, storedDurationMin } from './engine/anchor';
import { strings } from './strings';
import { occ } from './strings.occurrence';

export type PrayerTimes = Pick<PrayerDay, PrayerName> | undefined;

export interface EventDraft {
  title: string; kind: BlockKind; date: string; start: string; end: string; status: EventStatus;
  place_id: string; notes: string; is_exception: boolean; routine_id: string;
  /** Phase 3 (§3): a planned one-off trip between two places (kind 'commute' only). '' = none. */
  from_place_id: string; to_place_id: string;
  /** «اربط بوقت الصلاة» (contracts/algorithms.md §5). */
  anchored: boolean; anchor_prayer: PrayerName; anchor_dir: 'before' | 'after'; anchor_offset: string; duration_min: string;
}
export type EventErrors = Partial<Record<'title' | 'date' | 'times' | 'routine' | 'anchor' | 'duration' | 'route', string>>;

const TIME = /^([01]?\d|2[0-3]):[0-5]\d$/;
const pad5 = (t: string) => t.padStart(5, '0');
export const MAX_ANCHOR_OFFSET = 720;

/** Minutes between two HH:MM values (end <= start rolls to the next day); null when either is invalid. */
export function minutesBetween(start: string, end: string): number | null {
  if (!TIME.test(start) || !TIME.test(end)) return null;
  const [sh, sm] = pad5(start).split(':').map(Number);
  const [eh, em] = pad5(end).split(':').map(Number);
  let d = eh * 60 + em - (sh * 60 + sm);
  if (d <= 0) d += 24 * 60;
  return d;
}

const anchorFields = { anchored: false, anchor_prayer: 'maghrib' as PrayerName, anchor_dir: 'before' as const, anchor_offset: '0' };

export const emptyEventDraft = (dateISO: string): EventDraft => ({
  title: '', kind: 'other', date: dateISO, start: '09:00', end: '10:00', status: 'planned',
  place_id: '', notes: '', is_exception: false, routine_id: '', from_place_id: '', to_place_id: '', ...anchorFields, duration_min: '60',
});

export function draftFromEvent(e: CalEvent): EventDraft {
  const s = new Date(e.starts_at), en = new Date(e.ends_at);
  const off = e.anchor_offset_min ?? 0;
  return {
    title: e.title, kind: e.kind, date: toISODate(s), start: formatClock(s), end: formatClock(en), status: e.status,
    place_id: e.place_id ?? '', notes: e.notes ?? '', is_exception: e.is_exception, routine_id: e.routine_id ?? '',
    from_place_id: e.from_place_id ?? '', to_place_id: e.to_place_id ?? '',
    anchored: !!e.anchor_prayer, anchor_prayer: e.anchor_prayer ?? 'maghrib',
    anchor_dir: off < 0 ? 'before' : 'after', anchor_offset: String(Math.abs(off)),
    duration_min: String(Math.max(1, storedDurationMin(e.starts_at, e.ends_at))),
  };
}

/** Prefill for «تعديل لهذا اليوم»: an exception that replaces the routine block. */
export function draftFromBlock(b: ResolvedBlock, status: EventStatus = 'planned'): EventDraft {
  return {
    title: b.title, kind: b.kind, date: toISODate(new Date(b.start)), start: formatClock(b.start), end: formatClock(b.end), status,
    place_id: b.placeId ?? '', notes: '', is_exception: true, routine_id: b.routineId ?? '',
    from_place_id: '', to_place_id: '',
    ...anchorFields, duration_min: String(Math.max(1, storedDurationMin(b.start, b.end))),
  };
}

export const endsNextDay = (d: Pick<EventDraft, 'start' | 'end'>) => TIME.test(d.start) && TIME.test(d.end) && pad5(d.end) < pad5(d.start);

const signedOffset = (d: EventDraft) => (d.anchor_dir === 'before' ? -1 : 1) * Number(d.anchor_offset);
const intIn = (s: string, lo: number, hi: number) => /^\d+$/.test(s.trim()) && Number(s) >= lo && Number(s) <= hi;

/** Anchored start/end for the draft on its date, or null (not anchored / invalid input / no prayer times). */
export function anchorPreview(d: EventDraft, prayer: PrayerTimes): { start: Date; end: Date } | null {
  if (!d.anchored || !isValidISODate(d.date) || !intIn(d.anchor_offset, 0, MAX_ANCHOR_OFFSET) || !intIn(d.duration_min, 1, 24 * 60)) return null;
  return anchoredTimes(d.date, prayer, d.anchor_prayer, signedOffset(d), Number(d.duration_min));
}

/** Switching «اربط بوقت الصلاة» on: keep the event's current length as its duration. */
export const durationFromTimes = (d: Pick<EventDraft, 'start' | 'end' | 'duration_min'>): string => String(minutesBetween(d.start, d.end) ?? (Number(d.duration_min) || 60));

export function validateEventDraft(d: EventDraft, opts: { prayerAvailable?: boolean } = {}): EventErrors {
  const E = strings.eventForm.errors;
  const e: EventErrors = {};
  if (!d.title.trim()) e.title = E.title;
  if (!isValidISODate(d.date)) e.date = E.date;
  if (d.anchored && !intIn(d.anchor_offset, 0, MAX_ANCHOR_OFFSET)) e.anchor = E.anchor;
  if (d.anchored && opts.prayerAvailable) {
    if (!intIn(d.duration_min, 1, 24 * 60)) e.duration = E.duration;
  } else if (!TIME.test(d.start) || !TIME.test(d.end)) e.times = E.times;
  else if (pad5(d.start) === pad5(d.end)) e.times = E.same;
  if (d.is_exception && !d.routine_id) e.routine = E.routine;
  if (d.kind === 'commute' && d.from_place_id && d.from_place_id === d.to_place_id) e.route = occ.trip.same;
  return e;
}

/**
 * Row fields for `events`.
 * Anchored + prayer times known → starts_at/ends_at are the COMPUTED times (a cache; the engine recomputes on every view).
 * Anchored without prayer times → the typed times are stored (algorithms.md §5). When end < start it falls on the next day.
 */
export function eventDraftToPayload(d: EventDraft, prayer?: PrayerTimes) {
  const anchored = anchorPreview(d, prayer);
  let start: Date, end: Date;
  if (anchored) ({ start, end } = anchored);
  else {
    start = hhmmOn(d.date, pad5(d.start));
    end = hhmmOn(d.date, pad5(d.end));
    if (end.getTime() <= start.getTime()) end = addMinutes(end, 24 * 60);
  }
  return {
    title: d.title.trim(),
    kind: d.kind,
    starts_at: start.toISOString(),
    ends_at: end.toISOString(),
    status: d.status,
    place_id: d.place_id || null,
    routine_id: d.is_exception ? d.routine_id : (d.routine_id || null),
    notes: d.notes.trim() || null,
    is_exception: d.is_exception,
    anchor_prayer: d.anchored ? d.anchor_prayer : null,
    anchor_offset_min: d.anchored ? signedOffset(d) : 0,
    // Route only applies to commute events; written as null otherwise, never left stale.
    from_place_id: d.kind === 'commute' ? d.from_place_id || null : null,
    to_place_id: d.kind === 'commute' ? d.to_place_id || null : null,
  };
}
