// OWNER: Member 2 — pure field-mode logic (contracts/phase4_field.md §3, §4, §5, §8; vectors field_questions, field_answers, tasks_for_moment).
// Times are MINUTES since local midnight of TODAY (yesterday is negative). Integers only.
import type { PrayerKey } from '@/shared/constants/phase4';

export const ASKED_BLOCK_KINDS = ['university', 'course', 'work', 'other'] as const;
export const BLOCK_ASK_WINDOW_MIN = 360;
export const PRAYER_ASK_AFTER_END_MIN = 120;
export const WAKE_ASK_WINDOW_MIN = 240;
export const MISSED_LIMIT = 5;
export const MOMENT_TASKS_LIMIT = 5;

export type QuestionType = 'prayer_done' | 'prayer_depart' | 'wake' | 'block';
export type FieldItem =
  | { kind: 'block'; ref: string; block_kind: string; end_min: number; state: 'open' | 'answered' }
  | { kind: 'prayer'; ref: string; start_min: number; end_min: number; state: 'none' | 'departed' | 'answered' }
  | { kind: 'wake'; ref: string; wake_min: number; state: 'open' | 'answered' };
export interface PendingQuestions { now: { type: QuestionType; ref: string }[]; missed: { type: 'block'; ref: string }[] }

const PRIORITY: Record<QuestionType, number> = { prayer_done: 0, prayer_depart: 1, wake: 2, block: 3 };
const cmp = (a: string, b: string) => (a < b ? -1 : a > b ? 1 : 0);

export function pendingQuestions(fieldMode: boolean, skipped: ReadonlySet<string> | readonly string[], nowMin: number, items: FieldItem[]): PendingQuestions {
  if (!fieldMode) return { now: [], missed: [] };
  const skip = new Set(skipped);
  const asked: { type: QuestionType; ref: string; anchor: number }[] = [];
  const missed: { end: number; ref: string }[] = [];
  for (const it of items) {
    if (skip.has(it.ref)) continue;
    if (it.kind === 'block' && it.state === 'open' && (ASKED_BLOCK_KINDS as readonly string[]).includes(it.block_kind)) {
      if (it.end_min <= nowMin && nowMin < it.end_min + BLOCK_ASK_WINDOW_MIN) asked.push({ type: 'block', ref: it.ref, anchor: it.end_min });
      else if (nowMin >= it.end_min + BLOCK_ASK_WINDOW_MIN) missed.push({ end: it.end_min, ref: it.ref });
    } else if (it.kind === 'prayer' && (it.state === 'none' || it.state === 'departed')) {
      if (it.start_min <= nowMin && nowMin < it.end_min + PRAYER_ASK_AFTER_END_MIN) {
        asked.push({ type: it.state === 'none' ? 'prayer_depart' : 'prayer_done', ref: it.ref, anchor: it.start_min });
      }
    } else if (it.kind === 'wake' && it.state === 'open') {
      if (it.wake_min <= nowMin && nowMin < it.wake_min + WAKE_ASK_WINDOW_MIN) asked.push({ type: 'wake', ref: it.ref, anchor: it.wake_min });
    }
  }
  asked.sort((a, b) => PRIORITY[a.type] - PRIORITY[b.type] || b.anchor - a.anchor || cmp(a.ref, b.ref));
  missed.sort((a, b) => b.end - a.end || cmp(a.ref, b.ref));
  return {
    now: asked.map((a) => ({ type: a.type, ref: a.ref })),
    missed: missed.slice(0, MISSED_LIMIT).map((m) => ({ type: 'block' as const, ref: m.ref })),
  };
}

// ---- answers ----
export type BlockAnswerKind = 'planned' | 'other' | 'outside';
export type EndChoice = 'now' | 'planned_end' | 'at';
export interface BlockAnswerResult {
  event: { status: 'done' | 'skipped'; actual_start: number | null; actual_end: number | null };
  activity: { start: number; duration_min: number } | null;
}
export function blockAnswer(a: {
  answer: BlockAnswerKind; planned_start: number; planned_end: number; now: number;
  end_choice?: EndChoice; at_end?: number | null; at_start?: number | null;
}): BlockAnswerResult {
  const start = a.at_start ?? a.planned_start;
  const choice = a.end_choice ?? 'planned_end';
  const end = choice === 'now' ? a.now : choice === 'planned_end' ? a.planned_end : (a.at_end ?? a.planned_end);
  if (a.answer === 'planned') return { event: { status: 'done', actual_start: start, actual_end: end }, activity: null };
  const dur = end - start;
  return { event: { status: 'skipped', actual_start: null, actual_end: null }, activity: dur > 0 ? { start, duration_min: dur } : null };
}

/** The time away (depart..done) split by the CURRENT walk/prayer/return minutes (weights), integers half up, return = remainder. */
export function splitPrayer(depart: number, done: number, walk: number, prayer: number, ret: number): { walk_min: number; prayer_min: number; return_min: number } | null {
  const t = done - depart;
  const s = walk + prayer + ret;
  if (t <= 0 || s <= 0) return null;
  let w = Math.floor((2 * t * walk + s) / (2 * s));
  let p = Math.floor((2 * t * prayer + s) / (2 * s));
  let r = t - w - p;
  if (r < 0) { p += r; r = 0; if (p < 0) { w += p; p = 0; } }
  return { walk_min: w, prayer_min: p, return_min: r };
}

// ---- tasks of this moment (§8) ----
export interface MomentTask { id: string; prayer: PrayerKey | null | undefined; priority: number; group: string | null }
export function tasksForMoment(nowMin: number, prayerEnd: Partial<Record<PrayerKey, number>>, tasks: MomentTask[]): { ids: string[]; more: number } {
  const due = tasks
    .filter((t) => t.prayer != null && prayerEnd[t.prayer] !== undefined && (prayerEnd[t.prayer] as number) <= nowMin)
    .sort((a, b) => b.priority - a.priority || Number(a.group === null) - Number(b.group === null) || cmp(a.group ?? '', b.group ?? '') || cmp(a.id, b.id));
  return { ids: due.slice(0, MOMENT_TASKS_LIMIT).map((t) => t.id), more: Math.max(0, due.length - MOMENT_TASKS_LIMIT) };
}

/** A group name: trimmed, inner whitespace collapsed, cut to 60 characters; empty → null. */
export function normalizeGroup(name: string | null | undefined): string | null {
  if (name == null) return null;
  const g = name.split(/\s+/).filter(Boolean).join(' ').slice(0, 60).trim();
  return g || null;
}
