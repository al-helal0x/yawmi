// Member 3 — data access for goals & activities.
import { useMemo } from 'react';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { startOfWeek, toISODate, hhmmOn } from '@/shared/lib/time';
import type { Activity, Goal } from '@/shared/types/entities';
import { pick } from '../ideas/ui';
import { quickLogPayload } from './quickLog';

export const GOAL_FIELDS = ['id', 'title', 'domain', 'weekly_target_min', 'color', 'active', 'unit', 'weekly_target_pages'] as const;
export const ACTIVITY_FIELDS = ['id', 'goal_id', 'title', 'domain', 'started_at', 'duration_min', 'status', 'event_id', 'notes', 'pages'] as const;
export const goalPayload = (g: Goal) => pick(g, GOAL_FIELDS);
export const activityPayload = (a: Activity) => pick(a, ACTIVITY_FIELDS);

export const useGoals = () => useRows('goals');
export const useSaveGoal = () => useUpsertRow('goals');
export const useActivities = () => useRows('activities');
export const useSaveActivity = () => useUpsertRow('activities');
export const useDeleteActivity = () => useSoftDelete('activities');

/** Current week start as 'YYYY-MM-DD', per user_settings.week_start_day (default 6 = Saturday). */
export function useWeekStartISO(now: Date = new Date()): string {
  const { data: settings = [] } = useRows('user_settings');
  const day = settings[0]?.week_start_day ?? 6;
  return toISODate(startOfWeek(now, day >= 1 && day <= 7 ? day : 6));
}

/** minutes done per goal id for the week that starts on weekStartISO */
export function weeklyDoneByGoal(activities: Activity[], weekStartISO: string): Map<string, number> {
  const ws = hhmmOn(weekStartISO, '00:00');
  const we = new Date(ws.getFullYear(), ws.getMonth(), ws.getDate() + 7);
  const m = new Map<string, number>();
  for (const a of activities) {
    if (a.deleted_at || a.status !== 'done' || !a.goal_id) continue;
    const t = new Date(a.started_at).getTime();
    if (t >= ws.getTime() && t < we.getTime()) m.set(a.goal_id, (m.get(a.goal_id) ?? 0) + a.duration_min);
  }
  return m;
}

/** pages done per goal id for the week that starts on weekStartISO (activities without pages add nothing) */
export function weeklyPagesByGoal(activities: Activity[], weekStartISO: string): Map<string, number> {
  const ws = hhmmOn(weekStartISO, '00:00');
  const we = new Date(ws.getFullYear(), ws.getMonth(), ws.getDate() + 7);
  const m = new Map<string, number>();
  for (const a of activities) {
    if (a.deleted_at || a.status !== 'done' || !a.goal_id || !a.pages) continue;
    const t = new Date(a.started_at).getTime();
    if (t >= ws.getTime() && t < we.getTime()) m.set(a.goal_id, (m.get(a.goal_id) ?? 0) + a.pages);
  }
  return m;
}

/** Writes one DONE activity of a goal with optional pages (the timer stop of Member 2 uses this: `log.mutate({ goal, minutes, pages, startedAt })`). */
export function useLogGoalActivity() {
  const save = useSaveActivity();
  return {
    ...save,
    mutate: (a: { goal: Pick<Goal, 'id' | 'title' | 'domain'>; minutes: number; pages?: number | null; startedAt?: Date }, opts?: Parameters<typeof save.mutate>[1]) =>
      save.mutate(quickLogPayload(a.goal, a.minutes, a.startedAt ?? new Date(), a.pages ?? null), opts),
  };
}

export function useWeeklyProgress() {
  const weekStartISO = useWeekStartISO();
  const { data: activities = [] } = useActivities();
  return useMemo(() => ({ weekStartISO, done: weeklyDoneByGoal(activities, weekStartISO), pages: weeklyPagesByGoal(activities, weekStartISO) }), [weekStartISO, activities]);
}
