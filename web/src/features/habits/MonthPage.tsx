// Member 3 (round L) — the month board (/habits/month, design: Month).
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { toISODate } from '@/shared/lib/time';
import { Spinner } from '@/shared/ui';
import { ErrorNote, cardClass } from '../ideas/ui';
import { useHabitsData } from './data';
import { HABIT_COLORS } from './form';
import { habitDayProgress, habitsPeriod } from './logic';
import { addMonth, compareMonth, monthDays, monthName, monthOf, monthOfISO, monthWeeks, type Month } from './month';
import { strings as s } from './strings';
import { weekDays } from './week';

const navClass = 'min-h-11 rounded-xl bg-surface px-3.5 text-sm disabled:opacity-40';

export default function MonthPage() {
  const { habits, logs, weekStart, loading, error } = useHabitsData();
  const today = new Date();
  const todayISO = toISODate(today);
  const [month, setMonth] = useState<Month>(() => monthOf(new Date()));

  const days = monthDays(month);
  const period = (from: string, to: string) => habitsPeriod(habits, logs, from, to, todayISO, weekStart);
  const whole = period(days[0].iso, days[days.length - 1].iso);
  const isCurrent = compareMonth(month, monthOf(today)) === 0;
  const firstStart = habits.reduce((min, h) => (h.start_date < min ? h.start_date : min), todayISO);
  const week = weekDays(today, weekStart);
  // «اليوم» and «الأسبوع» belong to today, so they show beside the current month only.
  const tiles = [
    ...(isCurrent ? [
      { label: s.today, pct: habitDayProgress(habits, logs, todayISO, weekStart).pct },
      { label: s.week, pct: period(week[0].iso, week[6].iso).pct },
    ] : []),
    { label: s.month, pct: whole.pct },
  ];
  const past = days.filter((d) => d.iso <= todayISO);
  const weeks = monthWeeks(month, weekStart, todayISO);
  // One colour per calendar week, shared by the daily bars and the weekly rows.
  const colorOf = (iso: string) => HABIT_COLORS[weeks.findIndex((w) => w.some((d) => d.iso === iso)) % HABIT_COLORS.length];

  return (
    <div className="mx-auto max-w-md space-y-2.5">
      <Link to="/habits" className="inline-flex min-h-11 items-center text-sm text-brand">← {s.title}</Link>
      <div className="flex items-center justify-between">
        <h1 className="text-[22px] font-bold">{monthName(month, today)}</h1>
        <div className="flex gap-1">
          <button type="button" className={navClass} disabled={compareMonth(month, monthOfISO(firstStart)) <= 0} onClick={() => setMonth(addMonth(month, -1))}>{s.prev}</button>
          <button type="button" className={navClass} disabled={isCurrent} onClick={() => setMonth(addMonth(month, 1))}>{s.next}</button>
        </div>
      </div>
      <ErrorNote error={error} />
      {loading ? <Spinner /> : habits.length === 0 ? (
        <div className={`${cardClass} p-6 text-center`}>{s.empty}</div>
      ) : (
        <>
          <div className="flex gap-2">
            {tiles.map((t) => (
              <div key={t.label} className={`${cardClass} flex-1 p-2.5 text-center`}>
                <div className="text-[22px] font-bold text-brand">{s.percent(t.pct)}</div>
                <div className="text-xs text-muted">{t.label}</div>
              </div>
            ))}
          </div>

          <div className={`${cardClass} p-3.5`}>
            <div className="mb-2 flex justify-between">
              <b className="text-[15px]">{s.everyDay}</b>
              <span className="text-xs text-muted">{s.doneShare}</span>
            </div>
            <div role="img" aria-label={s.dailyChart} className="flex h-[120px] items-end gap-[3px]">
              {past.map((d) => (
                <div key={d.iso} className="flex-1 rounded-sm" style={{ height: `${habitDayProgress(habits, logs, d.iso, weekStart).pct ?? 0}%`, background: colorOf(d.iso) }} />
              ))}
            </div>
            {past.length > 0 && (
              <div className="mt-1 flex justify-between text-[11px] text-muted"><span>{past[0].date}</span><span>{past[past.length - 1].date}</span></div>
            )}
          </div>

          <div className={`${cardClass} p-3.5`}>
            <div className="mb-2 text-[15px] font-bold">{s.weekByWeek}</div>
            {weeks.map((w) => {
              const { pct } = period(w[0].iso, w[w.length - 1].iso);
              return (
                <div key={w[0].iso} className="mb-1.5 flex items-center gap-2 text-xs">
                  <span className="w-14">{w.length === 1 ? w[0].date : `${w[0].date} – ${w[w.length - 1].date}`}</span>
                  <div className="h-2 flex-1 overflow-hidden rounded-md bg-track">
                    <div className="h-full" style={{ width: `${pct ?? 0}%`, background: colorOf(w[0].iso) }} />
                  </div>
                  <b className="w-9">{s.percent(pct)}</b>
                </div>
              );
            })}
          </div>

          {whole.top.length > 0 && (
            <div className={`${cardClass} p-3.5`}>
              <div className="mb-2 text-[15px] font-bold">{s.steadiest}</div>
              <ol>
                {whole.top.map((t, i) => (
                  <li key={t.id}>
                    <Link to={`/habits/${t.id}`} className="flex min-h-11 items-center justify-between gap-2">
                      <span className="min-w-0 truncate">{i + 1}. {habits.find((h) => h.id === t.id)?.title}</span>
                      <b className="text-brand">{s.percent(t.pct)}</b>
                    </Link>
                  </li>
                ))}
              </ol>
            </div>
          )}
        </>
      )}
    </div>
  );
}
