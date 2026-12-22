// Member 3 (phase 4, round E) — task reminder instants, lead-time sanitizing and group names (contracts/phase4_field.md §8).
// Pure integer/calendar arithmetic; judged by contracts/test_vectors/task_reminders.json.
export const DEFAULT_ALLDAY_REMINDER_MIN = 540; // a task with only a date is due at 09:00 local
export const BEFORE_MIN_LIMIT = 1;
export const BEFORE_MAX_LIMIT = 43200;
export const BEFORE_COUNT_LIMIT = 5;
export const GROUP_MAX_LENGTH = 60;
/** Ready-made lead times of the task form (minutes): 10 min, 1 hour, 1 day, 2 days, 1 week. */
export const BEFORE_PRESETS = [10, 60, 1440, 2880, 10080] as const;

export type MomentKind = 'at' | 'prayer' | 'date';
export interface ReminderInput {
  kind: MomentKind;
  /** 'YYYY-MM-DD' (local) */ date: string;
  /** local minute of the day: of remind_at (`at`), or of the prayer (`prayer`); ignored for `date` */ minute: number;
  /** minutes after the prayer (may be negative); only for `prayer` */ offset_min: number;
  before_min: number[];
  now_date: string; now_min: number;
}
export interface ReminderInstant { at: string; before_min: number }

/** Lead times in minutes: only whole numbers 1..43200, no duplicates, at most 5 (the largest win), descending. */
export function sanitizeBefore(before: readonly number[] | null | undefined): number[] {
  const ok = new Set<number>();
  for (const b of before ?? []) if (Number.isInteger(b) && b >= BEFORE_MIN_LIMIT && b <= BEFORE_MAX_LIMIT) ok.add(b);
  return [...ok].sort((a, b) => b - a).slice(0, BEFORE_COUNT_LIMIT);
}

/** Trimmed, inner whitespace collapsed to single spaces, cut to 60 characters; empty or null → null. */
export function normalizeGroup(name: string | null | undefined): string | null {
  if (name == null) return null;
  const g = [...name.split(/\s+/).filter(Boolean).join(' ')].slice(0, GROUP_MAX_LENGTH).join('').trim();
  return g || null;
}

const dayMs = (iso: string): number => {
  const [y, m, d] = iso.split('-').map(Number);
  return Date.UTC(y, m - 1, d);
};
const p2 = (n: number) => String(n).padStart(2, '0');
/** absolute minutes since the UTC epoch of a local wall-clock `date` + `minute` (the calendar only, no time zone: DST never shifts it) */
const absMin = (date: string, minute: number): number => dayMs(date) / 60000 + minute;
function fmt(abs: number): string {
  const d = new Date(abs * 60000);
  return `${d.getUTCFullYear()}-${p2(d.getUTCMonth() + 1)}-${p2(d.getUTCDate())}T${p2(d.getUTCHours())}:${p2(d.getUTCMinutes())}`;
}

/**
 * Notification instants of one task: the due moment (before_min 0) plus one per sanitized lead time, only those STRICTLY after now,
 * ascending (ties: the larger lead first). Notification id = `<idea id>:r<before_min>`.
 */
export function reminderInstants(i: ReminderInput): ReminderInstant[] {
  const base = i.kind === 'at' ? i.minute : i.kind === 'prayer' ? i.minute + i.offset_min : DEFAULT_ALLDAY_REMINDER_MIN;
  const due = absMin(i.date, base);
  const now = absMin(i.now_date, i.now_min);
  return [0, ...sanitizeBefore(i.before_min)]
    .map((b) => ({ t: due - b, b }))
    .filter((x) => x.t > now)
    .sort((a, b) => a.t - b.t || b.b - a.b)
    .map((x) => ({ at: fmt(x.t), before_min: x.b }));
}

/** Notification id of one instant of a task. */
export const reminderId = (ideaId: string, beforeMin: number): string => `${ideaId}:r${beforeMin}`;
