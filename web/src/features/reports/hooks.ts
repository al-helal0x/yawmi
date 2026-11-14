// Member 3 — weekly report: Edge Function `weekly-report` when connected, local computation in Demo / on failure.
import { useMemo } from 'react';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/shared/lib/supabase';
import { isDemo } from '@/shared/lib/env';
import { useRows } from '@/shared/lib/useTable';
import { computeWeeklyReport, type ReportData, type WeeklyReport } from './compute';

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
