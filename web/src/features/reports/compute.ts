// Member 3 — local weekly report (Demo mode, and fallback when the Edge Function is unreachable).
// Output shape = contracts/edge_functions.md `weekly-report` response, field for field.
import type { Activity, CalEvent, Goal, Idea, JournalEntry, SleepLog, Trip } from '@/shared/types/entities';
import type { GoalDomain } from '@/shared/types/enums';
import { GoalDomainValues } from '@/shared/types/enums';
import { hhmmOn, toISODate } from '@/shared/lib/time';
import { sleepMinutes } from '../sleep/sleepStats';
import { tripMinutes } from '../places/tripStats';

export interface WeeklyReport {
  week_start: string; week_end: string;
  commute_min: number; free_min: number; invested_min: number;
  activities_count: number; ideas_captured: number; avg_sleep_min: number;
  goals: { goal_id: string; title: string; domain: GoalDomain; target_min: number; done_min: number }[];
  by_domain: Record<GoalDomain, number>;
  daily: { date: string; invested_min: number; sleep_min: number; mood: number | null; energy: number | null }[];
}

export interface ReportData {
  goals: Goal[]; activities: Activity[]; sleep: SleepLog[]; journal: JournalEntry[]; ideas: Idea[]; trips: Trip[]; events: CalEvent[];
}

export const addDaysISO = (iso: string, n: number): string => {
  const d = hhmmOn(iso, '00:00');
  return toISODate(new Date(d.getFullYear(), d.getMonth(), d.getDate() + n));
};

export function computeWeeklyReport(data: ReportData, weekStart: string): WeeklyReport {
  const dates = Array.from({ length: 7 }, (_, i) => addDaysISO(weekStart, i));
  const inWeek = (iso: string) => dates.includes(toISODate(new Date(iso)));
  const live = <T extends { deleted_at: string | null }>(xs: T[]) => xs.filter((x) => !x.deleted_at);

  const done = live(data.activities).filter((a) => a.status === 'done' && inWeek(a.started_at));
  const by_domain = Object.fromEntries(GoalDomainValues.map((d) => [d, 0])) as Record<GoalDomain, number>;
  const perGoal = new Map<string, number>();
  for (const a of done) {
    by_domain[a.domain] += a.duration_min;
    if (a.goal_id) perGoal.set(a.goal_id, (perGoal.get(a.goal_id) ?? 0) + a.duration_min);
  }

  const sleepByDay = new Map<string, number>(); // keyed by wake-up date
  for (const l of live(data.sleep)) if (inWeek(l.sleep_end)) { const k = toISODate(new Date(l.sleep_end)); sleepByDay.set(k, (sleepByDay.get(k) ?? 0) + sleepMinutes(l)); }
  const journalByDay = new Map(live(data.journal).map((j) => [j.entry_date, j]));

  const daily = dates.map((date) => ({
    date,
    invested_min: done.filter((a) => toISODate(new Date(a.started_at)) === date).reduce((n, a) => n + a.duration_min, 0),
    sleep_min: sleepByDay.get(date) ?? 0,
    mood: journalByDay.get(date)?.mood ?? null,
    energy: journalByDay.get(date)?.energy ?? null,
  }));

  const tripsInWeek = live(data.trips).filter((t) => inWeek(t.started_at));
  let commute_min = tripsInWeek.reduce((n, t) => n + (tripMinutes(t) ?? 0), 0);
  if (tripsInWeek.length === 0) {
    commute_min = live(data.events).filter((e) => e.kind === 'commute' && e.status !== 'skipped' && inWeek(e.starts_at))
      .reduce((n, e) => n + Math.max(0, Math.round((new Date(e.ends_at).getTime() - new Date(e.starts_at).getTime()) / 60000)), 0);
  }

  const sleepDays = [...sleepByDay.values()];
  return {
    week_start: weekStart, week_end: dates[6],
    commute_min, free_min: 0, // free_min needs the schedule engine; the contract allows clients to ignore it
    invested_min: done.reduce((n, a) => n + a.duration_min, 0),
    activities_count: done.length,
    ideas_captured: live(data.ideas).filter((i) => inWeek(i.created_at)).length,
    avg_sleep_min: sleepDays.length ? Math.round(sleepDays.reduce((a, b) => a + b, 0) / sleepDays.length) : 0,
    goals: live(data.goals).filter((g) => g.active).map((g) => ({ goal_id: g.id, title: g.title, domain: g.domain, target_min: g.weekly_target_min, done_min: perGoal.get(g.id) ?? 0 })),
    by_domain, daily,
  };
}

/** total progress across goals that have a target; each goal is capped at its target */
export function goalsProgress(goals: WeeklyReport['goals']): { done: number; target: number; pct: number } {
  const withTarget = goals.filter((g) => g.target_min > 0);
  const target = withTarget.reduce((n, g) => n + g.target_min, 0);
  const done = withTarget.reduce((n, g) => n + Math.min(g.done_min, g.target_min), 0);
  return { done, target, pct: target ? Math.round((done / target) * 100) : 0 };
}

export const hasAnyData = (r: WeeklyReport) => r.invested_min > 0 || r.avg_sleep_min > 0 || r.ideas_captured > 0 || r.commute_min > 0 || r.daily.some((d) => d.mood != null || d.energy != null);

export function delta(cur: number, prev: number): { diff: number; pct: number | null } {
  return { diff: cur - prev, pct: prev > 0 ? Math.round(((cur - prev) / prev) * 100) : null };
}
