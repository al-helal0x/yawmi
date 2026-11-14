// OWNER: Member 2 — 7-day grid starting at week_start_day, with free-time and commute totals per day.
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { ChevronLeft, ChevronRight } from 'lucide-react';
import { Card, PageHeader, Spinner } from '@/shared/ui';
import { BLOCK_KIND_COLORS } from '@/shared/types/enums';
import { toISODate } from '@/shared/lib/time';
import { useUserSettings } from '@/features/settings/useSettings';
import { addDaysISO, weekStartISOFor } from './dates';
import { formatClock, formatDayLabel, formatDuration } from './format';
import { useWeekDays } from './hooks';
import { strings } from './strings';

const S = strings.week;
const MAX_ROWS = 5;

export default function WeekPage() {
  const { settings } = useUserSettings();
  const todayISO = toISODate(new Date());
  const currentStart = weekStartISOFor(todayISO, settings.week_start_day);
  const [offset, setOffset] = useState(0);
  const startISO = addDaysISO(currentStart, offset * 7);
  const { days, isLoading } = useWeekDays(startISO);

  const sum = (f: (d: (typeof days)[number]) => number) => days.reduce((s, d) => s + f(d), 0);
  const anyPrayerMissing = days.some((d) => d.prayerMissing);

  return (
    <div className="space-y-4">
      <PageHeader title={S.title} actions={<Link to="/routines" className="text-sm font-medium text-brand hover:underline">{S.manageRoutines}</Link>} />

      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-1">
          <button aria-label={S.prev} onClick={() => setOffset((o) => o - 1)} className="rounded-lg p-2 hover:bg-slate-100"><ChevronRight size={20} /></button>
          <button aria-label={S.next} onClick={() => setOffset((o) => o + 1)} className="rounded-lg p-2 hover:bg-slate-100"><ChevronLeft size={20} /></button>
          {offset !== 0 && <button onClick={() => setOffset(0)} className="rounded-lg px-2 py-1 text-sm text-brand hover:bg-brand-light">{S.thisWeek}</button>}
        </div>
        <div className="text-sm font-medium">{formatDayLabel(startISO, { short: true })} – {formatDayLabel(addDaysISO(startISO, 6), { short: true })}</div>
      </div>

      {isLoading ? <Spinner /> : (
        <>
          <div className="grid grid-cols-2 gap-2 text-center">
            <Card><div className="text-base font-bold text-kind-free sm:text-xl">{formatDuration(sum((d) => d.totals.usableMin))}</div><div className="text-xs text-muted">{S.freeTotal}</div></Card>
            <Card><div className="text-base font-bold sm:text-xl">{formatDuration(sum((d) => d.totals.commuteMin))}</div><div className="text-xs text-muted">{S.commuteTotal}</div></Card>
          </div>
          {anyPrayerMissing && <p role="status" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">{S.prayerMissing}</p>}

          <div className="grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-4 xl:grid-cols-7">
            {days.map((d) => {
              const isToday = d.dateISO === todayISO;
              return (
                <Link
                  key={d.dateISO}
                  to={isToday ? '/today' : `/today?date=${d.dateISO}`}
                  className={`block rounded-xl border bg-surface p-3 shadow-sm transition hover:border-brand ${isToday ? 'border-brand ring-1 ring-brand' : 'border-slate-100'}`}
                >
                  <div className={`mb-2 text-sm font-bold ${isToday ? 'text-brand' : ''}`}>{formatDayLabel(d.dateISO, { short: true })}</div>
                  {d.blocks.length === 0 ? (
                    <div className="py-2 text-xs text-muted">{S.noBlocks}</div>
                  ) : (
                    <ul className="space-y-1">
                      {d.blocks.slice(0, MAX_ROWS).map((b, i) => (
                        <li key={`${b.start}-${i}`} className="flex items-center gap-1.5 text-xs">
                          <span className="h-2 w-2 shrink-0 rounded-full" style={{ background: BLOCK_KIND_COLORS[b.kind] }} aria-hidden />
                          <span className="tabular-nums text-muted" dir="ltr">{formatClock(b.start)}</span>
                          <span className="truncate">{b.title}</span>
                        </li>
                      ))}
                      {d.blocks.length > MAX_ROWS && <li className="text-xs text-muted">{S.more(d.blocks.length - MAX_ROWS)}</li>}
                    </ul>
                  )}
                  <div className="mt-3 space-y-0.5 border-t border-slate-100 pt-2 text-xs">
                    <div className="flex justify-between"><span className="text-muted">{S.free}</span><span className="font-medium text-kind-free">{formatDuration(d.totals.usableMin)}</span></div>
                    <div className="flex justify-between"><span className="text-muted">{S.commute}</span><span className="font-medium">{formatDuration(d.totals.commuteMin)}</span></div>
                  </div>
                </Link>
              );
            })}
          </div>
        </>
      )}
    </div>
  );
}
