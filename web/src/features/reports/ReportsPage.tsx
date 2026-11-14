// Member 3 — weekly report page (recharts).
import { useState } from 'react';
import { ChevronLeft, ChevronRight } from 'lucide-react';
import { startOfWeek, toISODate } from '@/shared/lib/time';
import { useRows } from '@/shared/lib/useTable';
import { Button, Card, EmptyState, PageHeader, Spinner } from '@/shared/ui';
import { fmtMinutes } from '../ideas/ui';
import Comparison from './charts/Comparison';
import DomainBars from './charts/DomainBars';
import GoalsRing from './charts/GoalsRing';
import MoodEnergy from './charts/MoodEnergy';
import SleepLine from './charts/SleepLine';
import { addDaysISO, hasAnyData } from './compute';
import { useReportData, useWeeklyReport } from './hooks';
import { strings as s } from './strings';

const Stat = ({ label, value }: { label: string; value: string }) => (
  <Card className="!p-3"><div className="text-xs text-muted">{label}</div><div className="text-xl font-bold">{value}</div></Card>
);
const Section = ({ title, children }: { title: string; children: React.ReactNode }) => (
  <Card><h2 className="mb-3 font-medium">{title}</h2>{children}</Card>
);

export default function ReportsPage() {
  const { data: settings = [] } = useRows('user_settings');
  const wsd = settings[0]?.week_start_day && settings[0].week_start_day >= 1 && settings[0].week_start_day <= 7 ? settings[0].week_start_day : 6;
  const currentStart = toISODate(startOfWeek(new Date(), wsd));
  const [weekStart, setWeekStart] = useState<string | null>(null);
  const ws = weekStart ?? currentStart;
  const { data, loading: dl } = useReportData();
  const cur = useWeeklyReport(ws, data, dl);
  const prev = useWeeklyReport(addDaysISO(ws, -7), data, dl);
  const r = cur.report;

  return (
    <div className="mx-auto max-w-4xl space-y-4">
      <PageHeader title={s.title} actions={ws !== currentStart && <Button variant="ghost" onClick={() => setWeekStart(null)}>{s.thisWeek}</Button>} />
      <div className="flex items-center justify-between rounded-xl bg-white p-2 shadow-sm">
        <button type="button" aria-label={s.prev} onClick={() => setWeekStart(addDaysISO(ws, -7))} className="rounded-lg p-2 hover:bg-slate-100"><ChevronRight size={20} /></button>
        <div className="text-center"><div className="text-xs text-muted">{s.week}</div><div className="font-medium" dir="ltr">{r.week_start} → {r.week_end}</div></div>
        <button type="button" aria-label={s.next} onClick={() => setWeekStart(addDaysISO(ws, 7))} className="rounded-lg p-2 hover:bg-slate-100"><ChevronLeft size={20} /></button>
      </div>
      {cur.fellBack && <div className="text-sm text-amber-600">{s.fallbackNote}</div>}

      {cur.loading ? <Spinner /> : !hasAnyData(r) && r.goals.length === 0 ? <EmptyState title={s.empty} hint={s.emptyHint} /> : (
        <>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-5">
            <Stat label={s.invested} value={fmtMinutes(r.invested_min)} />
            <Stat label={s.activities} value={String(r.activities_count)} />
            <Stat label={s.ideas} value={String(r.ideas_captured)} />
            <Stat label={s.sleepAvg} value={r.avg_sleep_min ? fmtMinutes(r.avg_sleep_min) : '—'} />
            <Stat label={s.commute} value={fmtMinutes(r.commute_min)} />
          </div>
          <div className="grid gap-4 md:grid-cols-2">
            <Section title={s.byDomain}><DomainBars report={r} /></Section>
            <Section title={s.goalsRing}><GoalsRing report={r} /></Section>
            <Section title={s.sleepLine}><SleepLine report={r} /></Section>
            <Section title={s.moodEnergy}><MoodEnergy report={r} /></Section>
          </div>
          <Section title={s.compare}><Comparison current={r} previous={prev.report} /></Section>
        </>
      )}
      {cur.source === 'local' && !cur.fellBack && !cur.loading && <p className="text-xs text-muted">{s.localNote}</p>}
    </div>
  );
}
