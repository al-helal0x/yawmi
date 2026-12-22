// OWNER: Member 2 — which tasks the card and the «قادم» list show (contract §8). Pure. Nothing here moves a block or writes an event.
import type { PrayerKey } from '@/shared/constants/phase4';
import type { Idea } from '@/shared/types/entities';
import { toISODate } from '@/shared/lib/time';
import { isOpenTask } from '../todayTasks';
import { addDaysISO } from '../dates';
import { normalizeGroup, type MomentTask } from './fieldLogic';

export const UPCOMING_DAYS = 7;
export const PRAYER_KEYS: readonly string[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

/** The date a task is due on ('YYYY-MM-DD'): `remind_date`, else the local date of `remind_at`; null = no moment. */
export function dueDate(i: Pick<Idea, 'remind_date' | 'remind_at'>): string | null {
  if (i.remind_date) return i.remind_date;
  if (i.remind_at) { const d = new Date(i.remind_at); return Number.isNaN(d.getTime()) ? null : toISODate(d); }
  return null;
}

/** Open tasks of today tied to a prayer (the glue filter of tasks_for_moment.json). */
export function momentCandidates(ideas: Idea[], todayISO: string): MomentTask[] {
  return ideas
    .filter((i) => isOpenTask(i) && i.remind_date === todayISO && !!i.remind_prayer && PRAYER_KEYS.includes(i.remind_prayer))
    .map((i) => ({ id: i.id, prayer: i.remind_prayer as PrayerKey, priority: i.priority, group: normalizeGroup(i.group_name) }));
}

export interface UpcomingTask { idea: Idea; date: string; sortKey: string }
/** Open tasks with a moment from today to 7 days ahead, soonest first (exact time, then prayer, then date only). Past instants of today are left out. */
export function upcomingTasks(ideas: Idea[], todayISO: string, now: Date): UpcomingTask[] {
  const last = addDaysISO(todayISO, UPCOMING_DAYS);
  return ideas
    .filter(isOpenTask)
    .flatMap((idea) => {
      const date = dueDate(idea);
      if (!date || date < todayISO || date > last) return [];
      if (!idea.remind_date && idea.remind_at && Date.parse(idea.remind_at) <= now.getTime()) return [];
      const when = !idea.remind_date && idea.remind_at ? new Date(idea.remind_at) : null;
      const time = when ? `${String(when.getHours()).padStart(2, '0')}:${String(when.getMinutes()).padStart(2, '0')}` : idea.remind_prayer ? '5' : '9';
      return [{ idea, date, sortKey: `${date}|${time}|${String(9 - idea.priority)}|${idea.id}` }];
    })
    .sort((a, b) => (a.sortKey < b.sortKey ? -1 : a.sortKey > b.sortKey ? 1 : 0));
}
