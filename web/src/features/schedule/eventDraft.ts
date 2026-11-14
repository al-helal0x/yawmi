// OWNER: Member 2 — pure logic behind EventForm, unit-tested.
import type { CalEvent } from '@/shared/types/entities';
import type { ResolvedBlock } from '@/shared/types/engine';
import type { BlockKind, EventStatus } from '@/shared/types/enums';
import { addMinutes, hhmmOn, toISODate } from '@/shared/lib/time';
import { formatClock } from './format';
import { isValidISODate } from './dates';
import { strings } from './strings';

export interface EventDraft {
  title: string; kind: BlockKind; date: string; start: string; end: string; status: EventStatus;
  place_id: string; notes: string; is_exception: boolean; routine_id: string;
}
export type EventErrors = Partial<Record<'title' | 'date' | 'times' | 'routine', string>>;

const TIME = /^([01]?\d|2[0-3]):[0-5]\d$/;

export const emptyEventDraft = (dateISO: string): EventDraft => ({
  title: '', kind: 'other', date: dateISO, start: '09:00', end: '10:00', status: 'planned',
  place_id: '', notes: '', is_exception: false, routine_id: '',
});

export function draftFromEvent(e: CalEvent): EventDraft {
  const s = new Date(e.starts_at), en = new Date(e.ends_at);
  return {
    title: e.title, kind: e.kind, date: toISODate(s), start: formatClock(s), end: formatClock(en), status: e.status,
    place_id: e.place_id ?? '', notes: e.notes ?? '', is_exception: e.is_exception, routine_id: e.routine_id ?? '',
  };
}

/** Prefill for «تعديل لهذا اليوم»: an exception that replaces the routine block. */
export function draftFromBlock(b: ResolvedBlock, status: EventStatus = 'planned'): EventDraft {
  return {
    title: b.title, kind: b.kind, date: toISODate(new Date(b.start)), start: formatClock(b.start), end: formatClock(b.end), status,
    place_id: b.placeId ?? '', notes: '', is_exception: true, routine_id: b.routineId ?? '',
  };
}

export const endsNextDay = (d: Pick<EventDraft, 'start' | 'end'>) => TIME.test(d.start) && TIME.test(d.end) && d.end < d.start.padStart(5, '0') && d.end !== d.start;

export function validateEventDraft(d: EventDraft): EventErrors {
  const E = strings.eventForm.errors;
  const e: EventErrors = {};
  if (!d.title.trim()) e.title = E.title;
  if (!isValidISODate(d.date)) e.date = E.date;
  if (!TIME.test(d.start) || !TIME.test(d.end)) e.times = E.times;
  else if (d.start.padStart(5, '0') === d.end.padStart(5, '0')) e.times = E.same;
  if (d.is_exception && !d.routine_id) e.routine = E.routine;
  return e;
}

/** Row fields for `events`. When the end time is earlier than the start it falls on the next day. */
export function eventDraftToPayload(d: EventDraft) {
  const start = hhmmOn(d.date, d.start.padStart(5, '0'));
  let end = hhmmOn(d.date, d.end.padStart(5, '0'));
  if (end.getTime() <= start.getTime()) end = addMinutes(end, 24 * 60);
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
  };
}
