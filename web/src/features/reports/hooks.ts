// Member 3 — weekly report: Edge Function `weekly-report` when connected, local computation in Demo / on failure.
import { useMemo } from 'react';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/shared/lib/supabase';
import { isDemo } from '@/shared/lib/env';
import { useRows } from '@/shared/lib/useTable';
import { buildDashboard, computeWeeklyReport, type EngineDay, type ReportData, type WeeklyReport } from './compute';
import { ledgerWindow } from './ledger';
import { useWeekDays } from '../schedule/hooks';
import { usePrayerTimesMany } from '../prayer/usePrayerTimes';
import { prayerDatesNeeded, targetSleepMinutes, type PrayerTimesByDate } from '../sleep/sleepAdherence';
import { toISODate as isoOf } from '@/shared/lib/time';
import { ganttRows, ideasFunnel, weekTripRoutes, addDaysISO as addDays } from './compute';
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
  const { days: prevDays } = useWeekDays(addDays(weekStart, -7)); // previous week: same commute source as the displayed week
  const prayers = usePrayerTimesMany(days.map((d) => d.dateISO)).data;
  const prevPrayers = usePrayerTimesMany(prevDays.map((d) => d.dateISO)).data;
  const places = useRows('places');
  const routines = useRows('routines');
  // Rule S: prayer times of the nights/wake dates of the last 14 nights, only needed for prayer-anchored sleep targets
  const sleepDates = useMemo(() => (settings.bedtime_prayer || settings.wake_prayer ? prayerDatesNeeded(data.sleep) : []), [settings.bedtime_prayer, settings.wake_prayer, data.sleep]);
  const sleepPrayers = usePrayerTimesMany(sleepDates).data;

  const model = useMemo(() => {
    // engine days + their ledger window [wake target .. bedtime target] (Rule A); the ledger itself is computed in buildDashboard
    const withBounds = (ds: typeof days, pr: typeof prayers): EngineDay[] => ds.map((d, k) => ({ dateISO: d.dateISO, blocks: d.blocks, win: ledgerWindow(d.dateISO, pr[k], settings) }));
    const engineDays = withBounds(days, prayers), enginePrev = withBounds(prevDays, prevPrayers);
    const routineMargins = Object.fromEntries((routines.data ?? []).map((r) => [r.id, r.margin_min]));
    const prayerMap: PrayerTimesByDate = {};
    sleepPrayers.forEach((p, k) => { if (p) prayerMap[sleepDates[k]] = { fajr: p.fajr, sunrise: p.sunrise, dhuhr: p.dhuhr, asr: p.asr, maghrib: p.maghrib, isha: p.isha }; });
    const m = buildDashboard({ settings, data, days: engineDays, prevDays: enginePrev, weekStart, today: isoOf(new Date()), dayName: S.weekday, routineMargins, prayerMap });
    return {
      ...m, targetSleepMin: targetSleepMinutes(settings),
      gantt: ganttRows(days.map((d) => d.dateISO), days, prayers), prayerMissing: days.some((d) => d.prayerMissing),
      funnel: ideasFunnel(data.ideas), tripRoutes: weekTripRoutes(data.trips, weekStart),
    };
  }, [data, days, prevDays, prayers, prevPrayers, settings, weekStart, routines.data, sleepPrayers, sleepDates]);

  return { ...model, places: places.data ?? [], loading, daysLoading, settings };
}
