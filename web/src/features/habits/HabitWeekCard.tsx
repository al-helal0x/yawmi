// Member 3 (round L) — one habit of the list: its title, the month share and the days of the current week.
import { Link } from 'react-router-dom';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { ErrorNote, cardClass } from '../ideas/ui';
import { HABIT_COLORS } from './form';
import { habitPeriod } from './logic';
import { strings as s } from './strings';
import { useHabitTap } from './useHabitTap';
import { canMark, monthRange, type WeekDay } from './week';

interface Props { habit: Habit; logs: readonly HabitLog[]; days: readonly WeekDay[]; today: Date; todayISO: string; weekStart: number }

export default function HabitWeekCard({ habit, logs, days, today, todayISO, weekStart }: Props) {
  const { rows, tap, dialog, pending, error } = useHabitTap(habit, logs);
  const { from, to } = monthRange(today);
  const month = habitPeriod(habit, logs, from, to, todayISO, weekStart);
  const color = habit.color || HABIT_COLORS[0];

  return (
    <li className={`${cardClass} px-3.5 py-2.5`}>
      <Link to={`/habits/${habit.id}`} aria-label={s.open(habit.title)} className="flex min-h-11 w-full items-center justify-between gap-2">
        <span className="min-w-0 truncate text-[15px] font-bold">{habit.title}</span>
        <span className="shrink-0 text-xs text-muted">{s.monthPct(month.pct)}</span>
      </Link>
      <div className="grid grid-cols-7">
        {days.map((day) => {
          const value = rows.get(day.iso)?.value ?? 0;
          const open = canMark(habit, day.iso, todayISO);
          const done = open && value >= habit.target;
          const partial = open && !done && habit.measure !== 'check' && value > 0;
          const label = s.cell(habit.title, s.dayName[day.dow], day.date) + (habit.measure !== 'check' ? s.cellValue(value, habit.target) : '');
          return (
            <button key={day.iso} type="button" aria-label={label} aria-pressed={done} disabled={!open || pending}
              onClick={() => tap(day.iso)} className="flex h-11 items-center justify-center">
              <span className={`flex h-[30px] w-[30px] items-center justify-center rounded-lg text-xs ${done ? 'text-white' : 'border-2 border-line bg-surface text-ink'} ${open ? '' : 'opacity-40'}`}
                style={done ? { background: color } : undefined}>
                {done ? '✓' : partial ? value : ''}
              </span>
            </button>
          );
        })}
      </div>
      <ErrorNote error={error} />
      {dialog}
    </li>
  );
}
