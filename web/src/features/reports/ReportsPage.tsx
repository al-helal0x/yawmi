// Member 3 (phase 2) — the dashboard: 11 widgets from contracts/dashboard_spec.md. Everything is computed locally from the tables.
import { useState } from 'react';
import { ChevronLeft, ChevronRight } from 'lucide-react';
import { startOfWeek, toISODate } from '@/shared/lib/time';
import { useRows } from '@/shared/lib/useTable';
import { Button, Spinner } from '@/shared/ui';
import { PrayerNameLabelAr } from '@/shared/types/enums';
import AdherenceChart from '../sleep/AdherenceChart';
import { adherenceStrings as ad } from '../sleep/strings';
import { Link } from 'react-router-dom';
import DailyStack from './charts/DailyStack';
import Gantt from './charts/Gantt';
import GoalsBars from './charts/GoalsBars';
import GoalsPages from './charts/GoalsPages';
import IdeasDonut from './charts/IdeasDonut';
import Insights from './charts/Insights';
import KpiCards from './charts/KpiCards';
import MoodEnergy from './charts/MoodEnergy';
import SleepArea from './charts/SleepArea';
import TimeDonut from './charts/TimeDonut';
import TripsBars from './charts/TripsBars';
import { addDaysISO } from './compute';
import { useDashboard } from './hooks';
import Widget from './Widget';
import { strings as s } from './strings';

export default function ReportsPage() {
  const { data: settings = [] } = useRows('user_settings');
  const wsd = settings[0]?.week_start_day && settings[0].week_start_day >= 1 && settings[0].week_start_day <= 7 ? settings[0].week_start_day : 6;
  const currentStart = toISODate(startOfWeek(new Date(), wsd));
  const [weekStart, setWeekStart] = useState<string | null>(null);
  const ws = weekStart ?? currentStart;
  const d = useDashboard(ws);
  const r = d.report;

  return (
    <div className="mx-auto max-w-6xl space-y-3">
      <p className="px-1 text-[13px] text-muted">{s.dashboardHint}</p>
      <div className="flex items-center justify-between rounded-2xl bg-surface p-2">
        <button type="button" aria-label={s.prev} onClick={() => setWeekStart(addDaysISO(ws, -7))} className="flex h-11 w-11 items-center justify-center rounded-xl hover:bg-fill"><ChevronRight size={20} /></button>
        <div className="text-center"><div className="text-xs text-muted">{s.week}</div><div className="text-[15px] font-bold" dir="ltr">{r.week_start} → {r.week_end}</div>{ws !== currentStart && <Button variant="ghost" className="min-h-11" onClick={() => setWeekStart(null)}>{s.thisWeek}</Button>}</div>
        <button type="button" aria-label={s.next} onClick={() => setWeekStart(addDaysISO(ws, 7))} className="flex h-11 w-11 items-center justify-center rounded-xl hover:bg-fill"><ChevronLeft size={20} /></button>
      </div>

      {d.daysLoading && !d.loading && <div className="text-xs text-muted" aria-live="polite">{s.updatingPrayer}</div>}
      {d.loading ? <Spinner /> : (
        <div className="grid grid-cols-1 gap-3 md:grid-cols-12" data-testid="dashboard">
          <div className="md:col-span-12"><KpiCards kpis={d.kpis} hasBedtimeTarget={d.hasBedtimeTarget} /></div>
          <Insights insights={d.insights} className="md:col-span-12" />
          <TimeDonut byKind={d.byKind} className="md:col-span-5" />
          <DailyStack rows={d.stack} className="md:col-span-7" />
          <GoalsBars goals={d.bars} className="md:col-span-5" />
          <GoalsPages goals={r.goals} className="md:col-span-12" />
          <Widget title={ad.title} desc={ad.chartDesc} className="md:col-span-7"
            value={d.adherence.bedtime_rate_pct != null ? `${d.adherence.bedtime_rate_pct}%` : undefined}
            empty={!d.hasBedtimeTarget ? null : d.last14.nights.length ? null : s.adherenceEmpty}>
            {!d.hasBedtimeTarget ? (
              <div className="rounded-xl bg-fill p-3 text-sm text-ink">{s.adherenceNoTarget} — <Link to="/settings" className="font-medium text-brand underline">{ad.setTarget}</Link></div>
            ) : <AdherenceChart nights={d.last14.nights} targetBedtime={d.settings.target_bedtime} anchorLabel={d.settings.bedtime_prayer ? `${PrayerNameLabelAr[d.settings.bedtime_prayer]} ${d.settings.bedtime_offset_min >= 0 ? '+' : '−'} ${Math.abs(d.settings.bedtime_offset_min)}` : undefined} tolerance={d.settings.bedtime_tolerance_min} />}
          </Widget>
          <SleepArea nights={d.last14.nights} targetMin={d.targetSleepMin} className="md:col-span-6" />
          <MoodEnergy report={r} className="md:col-span-6" />
          <Gantt rows={d.gantt} prayerMissing={d.prayerMissing} className="md:col-span-12" />
          <IdeasDonut counts={d.funnel} className="md:col-span-5" />
          <TripsBars routes={d.tripRoutes} places={d.places} className="md:col-span-7" />
        </div>
      )}
    </div>
  );
}
