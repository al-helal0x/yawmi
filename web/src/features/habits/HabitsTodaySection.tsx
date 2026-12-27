// OWNER: Member 3 (round L) — «عاداتي» on the Today page (contracts/habits.md §4, design: Today). Its counter is its own.
import { Link } from 'react-router-dom';
import { hhmmOn } from '@/shared/lib/time';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { ErrorNote, cardClass } from '../ideas/ui';
import { useHabitsData } from './data';
import { habitDayProgress, habitPeriod, habitsPeriod } from './logic';
import { strings as s } from './strings';
import { useHabitTap } from './useHabitTap';
import { weekDays } from './week';

function Ring({ pct }: { pct: number }) {
  return (
    <div className="relative h-[88px] w-[88px] shrink-0">
      <svg viewBox="0 0 88 88" className="h-full w-full -rotate-90" aria-hidden>
        <circle cx="44" cy="44" r="39" fill="none" strokeWidth="10" className="stroke-track" />
        {pct > 0 && <circle cx="44" cy="44" r="39" fill="none" strokeWidth="10" pathLength={100} strokeDasharray={`${pct} 100`} className="stroke-brand" />}
      </svg>
      <span className="absolute inset-0 flex items-center justify-center text-[17px] font-bold">{s.percent(pct)}</span>
    </div>
  );
}

function Row({ habit, logs, todayISO, done, week }: { habit: Habit; logs: readonly HabitLog[]; todayISO: string; done: boolean; week: string }) {
  const { rows, tap, dialog, pending, error } = useHabitTap(habit, logs);
  const value = rows.get(todayISO)?.value ?? 0;
  const unit = habit.measure === 'minutes' ? s.minutesUnit : habit.unit ?? '';
  const detail = habit.measure === 'check' ? null : s.dayValue(value, habit.target, unit);
  return (
    <li>
      <div className="flex min-h-11 items-center gap-1">
        <button type="button" aria-label={detail ? `${habit.title} · ${detail}` : habit.title} aria-pressed={done} disabled={pending}
          onClick={() => tap(todayISO)} className="flex h-11 w-11 shrink-0 items-center justify-center">
          <span className={`flex h-7 w-7 items-center justify-center rounded-lg ${done ? 'bg-brand text-white' : 'border-2 border-line bg-surface'}`}>{done ? '✓' : ''}</span>
        </button>
        <Link to={`/habits/${habit.id}`} className="flex min-h-11 min-w-0 flex-1 flex-col justify-center">
          <span className="truncate">{habit.title}</span>
          {detail && <span className="text-xs text-muted">{detail}</span>}
        </Link>
        <span className="shrink-0 text-xs text-muted">{week}</span>
      </div>
      <ErrorNote error={error} />
      {dialog}
    </li>
  );
}

export default function HabitsTodaySection({ todayISO }: { todayISO: string }) {
  const { habits, logs, weekStart, loading, error } = useHabitsData();
  if (loading) return null;
  if (error) return <ErrorNote error={error} />;
  if (habits.length === 0) {
    return (
      <p className="px-1 text-sm text-muted">
        {s.noHabitsLine} <Link to="/habits" className="inline-flex min-h-11 items-center text-brand">{s.addHabitsLink}</Link>
      </p>
    );
  }

  const day = habitDayProgress(habits, logs, todayISO, weekStart);
  const week = weekDays(hhmmOn(todayISO, '00:00'), weekStart);
  const from = week[0].iso;
  const to = week[6].iso;
  const weekPct = habitsPeriod(habits, logs, from, to, todayISO, weekStart).pct;
  const byId = new Map(habits.map((h) => [h.id, h]));
  const due = day.items.map((item) => ({ habit: byId.get(item.id) as Habit, done: item.done }));
  const left = due.filter((d) => !d.done).map((d) => d.habit.title);

  return (
    <section aria-label={s.title} className="space-y-2.5">
      {day.pct !== null && (
        <div className={`${cardClass} flex items-center gap-3.5 p-3.5`}>
          <Ring pct={day.pct} />
          <div className="min-w-0">
            <div role="status" className="text-[17px] font-bold">{s.dayCounter(day.done, day.total)}</div>
            {left.length > 0 && <div className="text-xs text-muted">{s.remaining(left)}</div>}
            <div className="text-xs text-brand">{s.weekPct(weekPct)}</div>
          </div>
        </div>
      )}
      <div className={`${cardClass} p-3.5`}>
        <div className="mb-1 flex items-center justify-between">
          <h2 className="text-[15px] font-bold">{s.title}</h2>
          {due.length > 0 && <span className="text-xs text-muted">{s.thisWeek}</span>}
        </div>
        {due.length === 0 ? (
          <p className="text-sm text-muted">{s.nothingDue}</p>
        ) : (
          <ul>
            {due.map(({ habit, done }) => {
              const t = habitPeriod(habit, logs, from, to, todayISO, weekStart);
              return <Row key={habit.id} habit={habit} logs={logs} todayISO={todayISO} done={done} week={s.ofWeek(t.done, t.expected)} />;
            })}
          </ul>
        )}
        <Link to="/habits" className="inline-flex min-h-11 items-center text-sm text-brand">{s.allHabits}</Link>
      </div>
    </section>
  );
}
