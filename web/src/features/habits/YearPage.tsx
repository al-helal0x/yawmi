// Member 3 (round M) — the year (/habits/year, design: Year).
import { useMemo } from 'react';
import { Link } from 'react-router-dom';
import { toISODate } from '@/shared/lib/time';
import { Spinner } from '@/shared/ui';
import { ErrorNote, cardClass } from '../ideas/ui';
import { useHabitsData } from './data';
import { habitsYear } from './insightsLogic';
import { yearDays } from './insightsView';
import { strings } from './strings';

const s = strings.year;
const tone = (pct: number | null): string =>
  pct === null ? 'bg-fill' : pct === 100 ? 'bg-brand' : pct > 0 ? 'bg-brand-mid' : 'bg-track';

export default function YearPage() {
  const { habits, logs, weekStart, loading, error } = useHabitsData();
  const todayISO = toISODate(new Date());
  const year = Number(todayISO.slice(0, 4));
  const view = habitsYear(habits, logs, year, todayISO, weekStart);
  // `habits` is a new array on each render; the rows behind it are what matter.
  const key = habits.map((h) => `${h.id}:${h.updated_at}`).join();
  const days = useMemo(() => yearDays(habits, logs, year, todayISO, weekStart), [key, logs, year, todayISO, weekStart]); // eslint-disable-line react-hooks/exhaustive-deps

  return (
    <div className="mx-auto max-w-md space-y-2.5">
      <div className="flex items-center justify-between">
        <h1 className="text-[22px] font-bold">{s.title(year)}</h1>
        <Link to="/habits" className="flex min-h-11 items-center rounded-xl bg-surface px-3.5 text-sm">{s.back}</Link>
      </div>
      <ErrorNote error={error} />
      {loading ? <Spinner /> : (
        <>
          <div className="grid grid-cols-3 gap-2">
            {view.months.map((pct, m) => (
              <div key={m} className={`${cardClass} p-2`}>
                <div className="mb-1.5 flex justify-between text-[11px]">
                  <span>{strings.months[m]}</span>
                  <b>{strings.percent(pct)}</b>
                </div>
                <div className="grid grid-cols-7 gap-0.5" aria-hidden>
                  {days[m].map((d, i) => <span key={i} className={`h-[9px] rounded-sm ${tone(d)}`} />)}
                </div>
              </div>
            ))}
          </div>
          {view.best !== null && (
            <div className={`${cardClass} p-3.5`}>
              <div className="text-[15px] font-bold">{s.best(strings.months[view.best - 1])}</div>
              {view.span && (
                <div className="text-xs text-muted">
                  {s.span(view.months[view.span[0] - 1]!, strings.months[view.span[0] - 1], view.months[view.span[1] - 1]!, strings.months[view.span[1] - 1])}
                </div>
              )}
            </div>
          )}
        </>
      )}
    </div>
  );
}
