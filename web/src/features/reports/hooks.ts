// Member 3 — weekly report: Edge Function `weekly-report` when connected, local computation in Demo / on failure.
import { useMemo } from 'react';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/shared/lib/supabase';
import { isDemo } from '@/shared/lib/env';
import { useRows } from '@/shared/lib/useTable';
import { computeWeeklyReport, type ReportData, type WeeklyReport } from './compute';
import { useWeekDays } from '../schedule/hooks';
import { usePrayerTimesMany } from '../prayer/usePrayerTimes';
import { adherenceBetween, targetSleepMinutes } from '../sleep/sleepAdherence';
import { toISODate as isoOf } from '@/shared/lib/time';
import { buildInsights, computeKpis, dailyDomainStack, elapsedDays, ganttRows, goalBars, ideasFunnel, timeByKind, weekTripRoutes, addDaysISO as addDays } from './compute';
import { strings as S } from './strings';

export function useReportData(): { data: ReportData; loading: boolean } {
  const goals = useRows('goals'), activities = useRows('activities'), sleep = useRows('sleep_logs'), journal = useRows('journal_entries');
  const ideas = useRows('ideas'), trips = useRows('trips'), events = useRows('events');
  const all = [goals, activities, sleep, journal, ideas, trips, events];
  const data = useMemo<ReportData>(() => ({
    goals: goals.data ?? [], activities: activities.data ?? [], sleep: sleep.data ?? [], journal: journal.data ?? [],
    ideas: ideas.data ?? [], trips: trips.data ?? [], events: events.data ?? [],
  }), [goals.data, activities.data, sleep.data, journal.data, ideas.data, trips.data, events.data]);
  return { data, loading: all.some((q) => q.isLoading) };
}

export interface ReportResult { report: WeeklyReport; source: 'server' | 'local'; fellBack: boolean }

/** `weekStart` = 'YYYY-MM-DD'. Server call is made only when Supabase is configured. */
export function useWeeklyReport(weekStart: string, data: ReportData, dataLoading: boolean) {
  const local = useMemo(() => computeWeeklyReport(data, weekStart), [data, weekStart]);
  const server = useQuery({
    queryKey: ['weekly-report', weekStart],
    enabled: !isDemo,
    retry: 1,
    queryFn: async (): Promise<WeeklyReport> => {
      const { data: res, error } = await supabase.functions.invoke('weekly-report', { body: { week_start: weekStart } });
      if (error) throw error;
      return res as WeeklyReport;
    },
  });
  if (isDemo) return { report: local, source: 'local', fellBack: false, loading: dataLoading } as ReportResult & { loading: boolean };
  if (server.data) return { report: server.data, source: 'server', fellBack: false, loading: false } as ReportResult & { loading: boolean };
  if (server.isError) return { report: local, source: 'local', fellBack: true, loading: dataLoading } as ReportResult & { loading: boolean };
  return { report: local, source: 'local', fellBack: false, loading: true } as ReportResult & { loading: boolean };
}

// ───────── Phase 2: the dashboard model (all local; `weekly-report` stays optional) ─────────

/** Everything the /reports dashboard shows for the week starting at `weekStart` (YYYY-MM-DD). */
export function useDashboard(weekStart: string) {
  const { data, loading } = useReportData();
  const { days, isLoading: daysLoading, settings } = useWeekDays(weekStart);
  const prayers = usePrayerTimesMany(days.map((d) => d.dateISO)).data;
  const places = useRows('places');

  const model = useMemo(() => {
    const prevStart = addDays(weekStart, -7), weekEnd = addDays(weekStart, 6), prevEnd = addDays(weekStart, -1), today = isoOf(new Date());
    const cur = computeWeeklyReport(data, weekStart), prev = computeWeeklyReport(data, prevStart);
    const adherence = adherenceBetween(settings, data.sleep, weekStart, weekEnd);
    const prevAdherence = adherenceBetween(settings, data.sleep, prevStart, prevEnd);
    const upto = adherenceBetween(settings, data.sleep, addDays(weekEnd, -400), weekEnd);   // chart window: last 14 nights ending this week
    const last14 = { ...upto, nights: upto.nights.slice(-14) };
    const hasBedtimeTarget = !!settings.target_bedtime;
    const bars = goalBars(cur.goals, weekStart, today);
    const freeMin = days.reduce((n, d) => n + d.totals.freeMin, 0);
    const insights = buildInsights({
      adherence, hasBedtimeTarget, goals: bars, elapsed: elapsedDays(weekStart, today), daily: cur.daily, freeMin, investedMin: cur.invested_min,
      inboxCount: ideasFunnel(data.ideas).inbox, commuteMin: cur.commute_min, prevCommuteMin: prev.commute_min, dayName: S.weekday,
    });
    return {
      report: cur, prev, adherence, hasBedtimeTarget, last14, targetSleepMin: targetSleepMinutes(settings), bars, insights,
      kpis: computeKpis(cur, prev, adherence, prevAdherence),
      byKind: timeByKind(days), stack: dailyDomainStack(data.activities, weekStart),
      gantt: ganttRows(days.map((d) => d.dateISO), days, prayers), prayerMissing: days.some((d) => d.prayerMissing),
      funnel: ideasFunnel(data.ideas), tripRoutes: weekTripRoutes(data.trips, weekStart),
    };
  }, [data, days, prayers, settings, weekStart]);

  return { ...model, places: places.data ?? [], loading, daysLoading, settings };
}
