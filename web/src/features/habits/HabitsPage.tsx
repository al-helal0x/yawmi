// Member 3 (round L) — «عاداتي» (/habits, design: Habits).
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { toISODate } from '@/shared/lib/time';
import { Button, EmptyState, Spinner } from '@/shared/ui';
import { ErrorNote, cardClass } from '../ideas/ui';
import { useHabitsData } from './data';
import HabitForm from './HabitForm';
import HabitWeekCard from './HabitWeekCard';
import { strings as s } from './strings';
import { weekDays, weekLabel } from './week';

export default function HabitsPage() {
  const { habits: list, logs, weekStart, loading, error } = useHabitsData();
  const [adding, setAdding] = useState(false);

  const today = new Date();
  const todayISO = toISODate(today);
  const days = weekDays(today, weekStart);

  return (
    <div className="mx-auto max-w-md space-y-2.5">
      <div className="flex items-center justify-between">
        <h1 className="text-[22px] font-bold">{s.title}</h1>
        <Button className="min-h-11" onClick={() => setAdding(true)}>{s.add}</Button>
      </div>
      <nav className="grid grid-cols-2 gap-2">
        {[
          { to: '/habits/routines', label: s.routine.title },
          { to: '/habits/review', label: s.review.link },
          { to: '/habits/year', label: s.year.link },
          { to: '/habits/week-stats', label: s.stats.link },
        ].map((x) => <Link key={x.to} to={x.to} className="flex min-h-11 items-center justify-center rounded-xl bg-surface text-sm">{x.label}</Link>)}
      </nav>
      <ErrorNote error={error} />
      {loading ? <Spinner /> : list.length === 0 ? (
        <div className={cardClass}><EmptyState title={s.empty} hint={s.emptyHint} /></div>
      ) : (
        <>
          <div className="text-xs text-muted">{weekLabel(days)}</div>
          <div className="grid grid-cols-7 px-3.5 text-center text-[11px] text-muted" aria-hidden>
            {days.map((d) => <span key={d.iso}>{s.dayLetter[d.dow]}</span>)}
          </div>
          <ul className="space-y-2.5">
            {list.map((h) => (
              <HabitWeekCard key={h.id} habit={h} logs={logs} days={days} today={today} todayISO={todayISO} weekStart={weekStart} />
            ))}
          </ul>
          <Link to="/habits/month" className="flex min-h-11 w-full items-center justify-center rounded-xl bg-surface text-sm">{s.showMonth}</Link>
        </>
      )}
      {adding && <HabitForm habits={list} onClose={() => setAdding(false)} />}
    </div>
  );
}
