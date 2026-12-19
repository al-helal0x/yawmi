// Member 3 (phase 4, round D) — habit_count of contracts/phase4_timer_habit.md §2. Pure; judged by contracts/test_vectors/habit_counts.json.
export interface HabitItem { days_ago: number; start_minute: number; status: string; deleted: boolean }

export const HABIT_WINDOW_MIN = 90;
export const HABIT_DAYS = 28;
export const HABIT_STEP_PCT = 10; // each counted activity adds 10 %
export const HABIT_MAX_COUNT = 5; // up to +50 %
export const HABIT_REASON_MIN_COUNT = 2;

/** Done, non-deleted activities of ONE goal that started within ±90 minutes of `nowMinute` (minute of the local day) during the last 28 days (days_ago 0..28). */
export function habitCount(items: HabitItem[], nowMinute: number): number {
  let n = 0;
  for (const it of items) {
    if (it.status !== 'done' || it.deleted) continue;
    if (it.days_ago < 0 || it.days_ago > HABIT_DAYS) continue;
    if (Math.abs(it.start_minute - nowMinute) > HABIT_WINDOW_MIN) continue;
    n++;
  }
  return n;
}

/** Score multiplier `1 + 0.1 * min(count, 5)`. */
export const habitFactor = (count: number): number => 1 + 0.1 * Math.min(count, HABIT_MAX_COUNT);

/** Local calendar-day number (days since a fixed local epoch, DST-safe). */
const dayNumber = (d: Date): number => Math.round(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86400000);

/** days_ago and start_minute of an activity start, in the user's local time, relative to `now`. */
export function habitItemOf(startedAt: string | Date, status: string, deleted: boolean, now: Date): HabitItem | null {
  const s = new Date(startedAt);
  if (Number.isNaN(s.getTime())) return null;
  return { days_ago: dayNumber(now) - dayNumber(s), start_minute: s.getHours() * 60 + s.getMinutes(), status, deleted };
}

export const minuteOfDay = (d: Date): number => d.getHours() * 60 + d.getMinutes();
