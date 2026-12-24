// تنفيذ ReportStore فوق عميل Supabase بصلاحيات المستخدم (RLS تعمل، ولا service_role).
import type { SupabaseClient } from 'npm:@supabase/supabase-js@2';
import type { ReportStore } from './handler.ts';
import { addDays, type ReportData } from './report.ts';

export function supabaseReportStore(client: SupabaseClient): ReportStore {
  return {
    async load(userId, { fromIso, toIso }, weekStart) {
      const weekEnd = addDays(weekStart, 6);
      const q = (table: string, columns: string) =>
        client.from(table).select(columns).eq('user_id', userId).is('deleted_at', null);

      const [settings, trips, events, activities, sleep, journal, ideas, goals] = await Promise.all([
        client.from('user_settings').select('timezone').eq('user_id', userId).is('deleted_at', null).maybeSingle(),
        q('trips', 'started_at, ended_at, duration_min').gte('started_at', fromIso).lt('started_at', toIso),
        q('events', 'kind, status, starts_at, ends_at').gte('starts_at', fromIso).lt('starts_at', toIso),
        q('activities', 'goal_id, domain, started_at, duration_min, status, pages').gte('started_at', fromIso).lt('started_at', toIso),
        q('sleep_logs', 'sleep_start, sleep_end').gte('sleep_end', fromIso).lt('sleep_end', toIso),
        q('journal_entries', 'entry_date, mood, energy').gte('entry_date', weekStart).lte('entry_date', weekEnd),
        q('ideas', 'created_at').gte('created_at', fromIso).lt('created_at', toIso),
        q('goals', 'id, title, domain, weekly_target_min, active, unit, weekly_target_pages').order('created_at', { ascending: true }),
      ]);

      for (const r of [settings, trips, events, activities, sleep, journal, ideas, goals]) {
        if (r.error) throw r.error;
      }
      const rows = <K extends keyof ReportData>(r: { data: unknown }): ReportData[K] =>
        ((r.data ?? []) as unknown) as ReportData[K];
      return {
        timezone: (settings.data as { timezone?: string } | null)?.timezone ?? 'UTC',
        trips: rows<'trips'>(trips),
        events: rows<'events'>(events),
        activities: rows<'activities'>(activities),
        sleep_logs: rows<'sleep_logs'>(sleep),
        journal: rows<'journal'>(journal),
        ideas: rows<'ideas'>(ideas),
        goals: rows<'goals'>(goals),
      };
    },
  };
}
