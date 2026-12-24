// Member 3 (phase 4, round E) — the moment of a task, lead times, groups and batches (contracts/phase4_field.md §8). Pure; tested in taskMoment.test.ts.
// Columns written (no others): remind_at, remind_prayer, remind_offset_min, remind_date, remind_before_min, group_name.
import type { Idea } from '@/shared/types/entities';
import type { PrayerKey } from '@/shared/constants/phase4';
import { PRAYERS } from '@/shared/constants/phase4';
import { fromLocalInput, toLocalInput } from './ui';
import { newTaskPayload } from './tasks';
import { normalizeGroup, reminderInstants, sanitizeBefore, type MomentKind, type ReminderInput, type ReminderInstant } from './reminders';

export type MomentChoice = 'none' | 'prayer' | 'at' | 'date';
export interface MomentDraft {
  choice: MomentChoice;
  prayer: PrayerKey;
  /** minutes after the prayer, may be negative (text field) */ offset: string;
  /** 'YYYY-MM-DD' (prayer and date-only) */ date: string;
  /** datetime-local value (exact time) */ at: string;
  before: number[];
}
export const emptyDraft = (): MomentDraft => ({ choice: 'none', prayer: 'dhuhr', offset: '0', date: '', at: '', before: [] });

export const OFFSET_LIMIT = 720;
export type MomentError = 'dateRequired' | 'atInvalid' | 'offsetInvalid';
export type MomentPatch = Pick<Idea, 'remind_at' | 'remind_prayer' | 'remind_offset_min' | 'remind_date'> & { remind_before_min: number[] };

/** The draft of an existing task (precedence as in phase 2: prayer, then exact time, then date only). */
export function draftOf(i: Pick<Idea, 'remind_at' | 'remind_prayer' | 'remind_offset_min' | 'remind_date' | 'remind_before_min'>): MomentDraft {
  const before = sanitizeBefore(i.remind_before_min ?? []);
  if (i.remind_prayer && (PRAYERS as readonly string[]).includes(i.remind_prayer))
    return { choice: 'prayer', prayer: i.remind_prayer as PrayerKey, offset: String(i.remind_offset_min ?? 0), date: i.remind_date ?? '', at: '', before };
  if (i.remind_at) return { ...emptyDraft(), choice: 'at', at: toLocalInput(i.remind_at), before };
  if (i.remind_date) return { ...emptyDraft(), choice: 'date', date: i.remind_date, before };
  return emptyDraft();
}

/** Draft → the columns to write. «بدون» clears everything (lead times too: they need a moment). */
export function patchOfDraft(d: MomentDraft): { ok: true; patch: MomentPatch } | { ok: false; error: MomentError } {
  const none: MomentPatch = { remind_at: null, remind_prayer: null, remind_offset_min: 0, remind_date: null, remind_before_min: [] };
  const before = sanitizeBefore(d.before);
  if (d.choice === 'none') return { ok: true, patch: none };
  if (d.choice === 'date') return d.date ? { ok: true, patch: { ...none, remind_date: d.date, remind_before_min: before } } : { ok: false, error: 'dateRequired' };
  if (d.choice === 'at') {
    const iso = fromLocalInput(d.at);
    // exact time: remind_at is the reference of the reminder; remind_date (its local date) lets the task enter «مستحقة اليوم»
    return iso ? { ok: true, patch: { ...none, remind_at: iso, remind_date: localDateOf(iso), remind_before_min: before } } : { ok: false, error: 'atInvalid' };
  }
  const off = Number(d.offset.trim() === '' ? 0 : d.offset);
  if (!Number.isInteger(off) || Math.abs(off) > OFFSET_LIMIT) return { ok: false, error: 'offsetInvalid' };
  if (!d.date) return { ok: false, error: 'dateRequired' };
  return { ok: true, patch: { ...none, remind_prayer: d.prayer, remind_offset_min: off, remind_date: d.date, remind_before_min: before } };
}

const pad2 = (n: number) => String(n).padStart(2, '0');
/** local calendar date 'YYYY-MM-DD' of an ISO instant */
export function localDateOf(iso: string): string {
  const d = new Date(iso);
  return `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}`;
}

/**
 * The reminder columns saved by the idea DETAIL page (it has a datetime field and a prayer block, but no date-only field).
 * - prayer: remind_prayer + offset + remind_date = the chosen date;
 * - exact time: remind_date = its local date;
 * - neither: a date-only task KEEPS its remind_date. Cleared only when it was derived from the old exact time, or the task had a prayer that is now removed.
 */
export function detailRemindColumns(
  idea: Pick<Idea, 'remind_at' | 'remind_prayer' | 'remind_date'>,
  f: { remindLocal: string; prayer: string; offset: number; date: string },
): Pick<Idea, 'remind_at' | 'remind_prayer' | 'remind_offset_min' | 'remind_date'> {
  const at = fromLocalInput(f.remindLocal);
  if (f.prayer) return { remind_at: at, remind_prayer: f.prayer as Idea['remind_prayer'], remind_offset_min: f.offset, remind_date: f.date };
  if (at) return { remind_at: at, remind_prayer: null, remind_offset_min: 0, remind_date: localDateOf(at) };
  const derived = idea.remind_at ? localDateOf(idea.remind_at) : null;
  const keep = !idea.remind_prayer && idea.remind_date && idea.remind_date !== derived ? idea.remind_date : null;
  return { remind_at: null, remind_prayer: null, remind_offset_min: 0, remind_date: keep };
}

export const toggleBefore = (before: number[], b: number): number[] => (before.includes(b) ? before.filter((x) => x !== b) : sanitizeBefore([...before, b]));

// ---- batches ----
export const MAX_BATCH = 50;
/** One task per non-empty line (trimmed, inner spaces collapsed), at most 50. */
export function batchTitles(text: string): string[] {
  return text.split(/\r?\n/).map((l) => l.split(/\s+/).filter(Boolean).join(' ')).filter(Boolean).slice(0, MAX_BATCH);
}
/** N task payloads with one shared group and one shared moment. */
export function batchPayloads(text: string, group: string | null | undefined, moment: MomentPatch) {
  const g = normalizeGroup(group);
  const out = [];
  for (const t of batchTitles(text)) {
    const p = newTaskPayload(t);
    if (p) out.push({ ...p, ...moment, group_name: g });
  }
  return out;
}

// ---- grouping ----
export interface TaskGroup { name: string | null; tasks: Idea[] }
/** Group open tasks by normalized group_name, keeping the incoming order; named groups in first-appearance order, the ungrouped last. */
export function groupTasks(tasks: Idea[]): TaskGroup[] {
  const named = new Map<string, Idea[]>(), free: Idea[] = [];
  for (const t of tasks) {
    const g = normalizeGroup(t.group_name);
    if (g) named.set(g, [...(named.get(g) ?? []), t]); else free.push(t);
  }
  return [...[...named.entries()].map(([name, ts]) => ({ name, tasks: ts })), ...(free.length ? [{ name: null, tasks: free }] : [])];
}

// ---- instants / upcoming (web has no push: «قادم») ----
const p2 = (n: number) => String(n).padStart(2, '0');
export const isoOfLocal = (d: Date) => `${d.getFullYear()}-${p2(d.getMonth() + 1)}-${p2(d.getDate())}`;
export const minuteOfLocal = (d: Date) => d.getHours() * 60 + d.getMinutes();

/** Reminder input of a task, or null when it has no moment (or the prayer minute of its date is unknown). */
export function reminderInputOf(i: Idea, now: Date, prayerMinute: (dateISO: string, prayer: PrayerKey) => number | null): ReminderInput | null {
  const d = draftOf(i);
  const base = { before_min: d.before, now_date: isoOfLocal(now), now_min: minuteOfLocal(now) };
  if (d.choice === 'prayer') {
    const m = prayerMinute(d.date, d.prayer);
    return m == null || !d.date ? null : { ...base, kind: 'prayer' as MomentKind, date: d.date, minute: m, offset_min: i.remind_offset_min ?? 0 };
  }
  if (d.choice === 'at') { const t = new Date(i.remind_at as string); return Number.isNaN(t.getTime()) ? null : { ...base, kind: 'at', date: isoOfLocal(t), minute: minuteOfLocal(t), offset_min: 0 }; }
  if (d.choice === 'date') return { ...base, kind: 'date', date: d.date, minute: 0, offset_min: 0 };
  return null;
}

export interface UpcomingTask { task: Idea; due: ReminderInstant }
/** Open tasks whose due moment (before_min 0) falls strictly after now and within the next `days` days, soonest first. */
export function upcomingTasks(tasks: Idea[], now: Date, prayerMinute: (dateISO: string, prayer: PrayerKey) => number | null, days = 7): UpcomingTask[] {
  const limit = new Date(now.getFullYear(), now.getMonth(), now.getDate() + days + 1, 0, 0).getTime();
  const out: UpcomingTask[] = [];
  for (const t of tasks) {
    if (t.kind !== 'task' || t.deleted_at || (t.status !== 'inbox' && t.status !== 'active')) continue;
    const inp = reminderInputOf(t, now, prayerMinute);
    if (!inp) continue;
    const due = reminderInstants({ ...inp, before_min: [] })[0];
    if (!due) continue;
    const [dd, tt] = due.at.split('T'), [y, m, da] = dd.split('-').map(Number), [h, mi] = tt.split(':').map(Number);
    if (new Date(y, m - 1, da, h, mi).getTime() < limit) out.push({ task: t, due });
  }
  return out.sort((a, b) => a.due.at.localeCompare(b.due.at) || a.task.id.localeCompare(b.task.id));
}
