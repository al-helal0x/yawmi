// Member 3 (round M) — pure helpers of the year, review and week stats screens.
import { toISODate } from '@/shared/lib/time';
import type { Activity, Habit, HabitLog, JournalEntry } from '@/shared/types/entities';
import type { StatActivity } from './insightsLogic';
import { habitDayProgress } from './logic';

export const toStatActivity = (a: Activity): StatActivity => ({
  local_date: toISODate(new Date(a.started_at)),
  duration_min: a.duration_min,
  domain: a.domain,
  goal_id: a.goal_id,
  status: a.status,
  deleted: Boolean(a.deleted_at),
});

/** Minutes as hours with one decimal, half up, integers only: 170 → «2.8». */
export const hoursLabel = (min: number): string => {
  const tenths = Math.floor((min + 3) / 6);
  return `${Math.floor(tenths / 10)}.${tenths % 10}`;
};

/** The day's share of done habits, for every day of each month; null when nothing is due or the day is still to come. */
export function yearDays(habits: readonly Habit[], logs: readonly HabitLog[], year: number, todayISO: string, weekStartIso: number): (number | null)[][] {
  // One habit's rows at a time: the day rules scan every row they are given.
  const own = habits.map((habit) => ({ habit, rows: logs.filter((l) => l.habit_id === habit.id) }));
  return Array.from({ length: 12 }, (_, m) =>
    Array.from({ length: new Date(year, m + 1, 0).getDate() }, (_, i) => {
      const date = toISODate(new Date(year, m, i + 1));
      if (date > todayISO) return null;
      let done = 0;
      let total = 0;
      for (const { habit, rows } of own) {
        const day = habitDayProgress([habit], rows, date, weekStartIso);
        done += day.done;
        total += day.total;
      }
      return total === 0 ? null : Math.floor((200 * done + total) / (2 * total));
    }));
}

/** «خفّضها إلى N»: the habit becomes N times a week. */
export const loweredHabit = (habit: Habit, n: number) => ({ ...habit, freq: 'weekly', weekly_count: n, days_mask: 0 });

/** Only the date and the mood are sent for an existing entry, so its text is never touched. */
export const moodWrite = (entry: JournalEntry | undefined, todayISO: string, mood: number) =>
  entry ? { id: entry.id, entry_date: entry.entry_date, mood } : { entry_date: todayISO, body: '', mood };
