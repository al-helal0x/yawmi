// Member 3 (round L) — one habit (/habits/:id, design: HabitDetail): the month, correcting a day, usual days.
import { useState } from 'react';
import { Link, Navigate, useParams } from 'react-router-dom';
import { ChevronLeft, ChevronRight } from 'lucide-react';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import { toISODate } from '@/shared/lib/time';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { Button, Spinner } from '@/shared/ui';
import { ErrorNote, cardClass } from '../ideas/ui';
import { useHabitsData } from './data';
import { HABIT_COLORS } from './form';
import HabitForm from './HabitForm';
import { governingLogs, habitPeriod, weekdayPattern } from './logic';
import { addMonth, compareMonth, doneCount, leadingBlanks, monthDays, monthName, monthOf, monthOfISO, timeLabel, type Month } from './month';
import { strings as s } from './strings';
import ValueDialog from './ValueDialog';
import { canMark, logWrite, tapValue, type WeekDay } from './week';

export default function HabitDetailPage() {
  const { id } = useParams();
  const { habits, logs, weekStart, loading, error } = useHabitsData();
  const habit = habits.find((h) => h.id === id);
  if (loading) return <Spinner />;
  if (error) return <ErrorNote error={error} />;
  // Unknown or just deleted.
  if (!habit) return <Navigate to="/habits" replace />;
  return <Detail key={habit.id} habit={habit} habits={habits} logs={logs} weekStart={weekStart} />;
}

function Tile({ value, label }: { value: string | number; label: string }) {
  return (
    <div className={`${cardClass} flex-1 p-2.5 text-center`}>
      <div className="text-xl font-bold text-brand">{value}</div>
      <div className="text-xs text-muted">{label}</div>
    </div>
  );
}

function Detail({ habit, habits, logs, weekStart }: { habit: Habit; habits: readonly Habit[]; logs: readonly HabitLog[]; weekStart: number }) {
  const today = new Date();
  const todayISO = toISODate(today);
  const [month, setMonth] = useState<Month>(() => monthOf(new Date()));
  const [editing, setEditing] = useState(false);
  const [typing, setTyping] = useState<WeekDay | null>(null);
  const save = useUpsertRow('habit_logs');
  const { data: goals = [] } = useRows('goals');

  const days = monthDays(month);
  const from = days[0].iso;
  const to = days[days.length - 1].iso;
  const rows = governingLogs(habit.id, logs);
  const share = habitPeriod(habit, logs, from, to, todayISO, weekStart);
  const pattern = weekdayPattern(habit, logs, from, to, todayISO, weekStart);
  const color = habit.color || HABIT_COLORS[0];
  const isCurrent = compareMonth(month, monthOf(today)) === 0;
  const goal = goals.find((g) => g.id === habit.goal_id && !g.deleted_at);
  const columns = Array.from({ length: 7 }, (_, i) => ((weekStart - 1 + i) % 7) + 1);

  const write = (dateISO: string, value: number) => save.mutate(logWrite(habit.id, logs, dateISO, value));
  const tap = (day: WeekDay) => {
    if (habit.measure !== 'check') return setTyping(day);
    write(day.iso, tapValue(habit, rows.get(day.iso)?.value ?? 0));
  };

  return (
    <div className="mx-auto max-w-md space-y-2.5">
      <Link to="/habits" className="inline-flex min-h-11 items-center text-sm text-brand">← {s.title}</Link>
      <div className="flex items-center justify-between gap-2">
        <h1 className="min-w-0 text-[22px] font-bold">{habit.title}</h1>
        <button type="button" className="min-h-11 shrink-0 rounded-xl bg-surface px-3.5 text-sm" onClick={() => setEditing(true)}>{s.editButton}</button>
      </div>
      <div className="flex gap-2">
        <Tile value={s.percent(share.pct)} label={isCurrent ? s.thisMonth : monthName(month, today)} />
        <Tile value={doneCount(habit, logs, from, to < todayISO ? to : todayISO)} label={s.doneDays} />
        <Tile value={timeLabel(habit)} label={s.habitTime} />
      </div>

      <div className={`${cardClass} p-3.5`}>
        <div className="mb-1 flex items-center justify-between">
          <button type="button" aria-label={s.prevMonth} className="flex h-11 w-11 items-center justify-center rounded-xl disabled:opacity-30"
            disabled={compareMonth(month, monthOfISO(habit.start_date)) <= 0} onClick={() => setMonth(addMonth(month, -1))}><ChevronRight size={20} /></button>
          <div className="text-center">
            <div className="text-[15px] font-bold">{monthName(month, today)}</div>
            <div className="text-xs text-muted">{s.tapToFix}</div>
          </div>
          <button type="button" aria-label={s.nextMonth} className="flex h-11 w-11 items-center justify-center rounded-xl disabled:opacity-30"
            disabled={isCurrent} onClick={() => setMonth(addMonth(month, 1))}><ChevronLeft size={20} /></button>
        </div>
        <div className="grid grid-cols-7 gap-0.5 text-center">
          {columns.map((dow) => <span key={dow} className="text-[11px] text-muted">{s.dayShort[dow]}</span>)}
          {Array.from({ length: leadingBlanks(month, weekStart) }, (_, i) => <span key={`blank-${i}`} />)}
          {days.map((day) => {
            const value = rows.get(day.iso)?.value ?? 0;
            const open = canMark(habit, day.iso, todayISO);
            const done = open && value >= habit.target;
            // A day without the target stays neutral; today and days that cannot be marked are only outlined.
            const tone = done ? 'text-white' : open && day.iso < todayISO ? 'bg-track' : 'border border-track';
            const label = s.cell(habit.title, s.dayName[day.dow], day.date) + (habit.measure !== 'check' ? s.cellValue(value, habit.target) : '');
            return (
              <button key={day.iso} type="button" aria-label={label} aria-pressed={done} disabled={!open || save.isPending} onClick={() => tap(day)} className="flex h-11 items-center">
                <span className={`flex h-9 w-full items-center justify-center rounded-[9px] text-xs ${tone} ${open ? '' : 'text-muted'}`} style={done ? { background: color } : undefined}>
                  {day.date}
                </span>
              </button>
            );
          })}
        </div>
        <ErrorNote error={save.error} />
      </div>

      {pattern && (
        <div className={`${cardClass} p-3.5`}>
          <div className="mb-2 text-[15px] font-bold">{s.usualDays}</div>
          <div className="flex items-end gap-1.5">
            {columns.map((dow) => {
              const pct = pattern[String(dow)];
              return (
                <div key={dow} className="flex flex-1 flex-col items-center gap-1 text-[11px]">
                  <span>{s.percent(pct)}</span>
                  <div className="flex h-[60px] w-full items-end">
                    {pct !== null && <div className={`w-full rounded-[5px] ${pct === 100 ? 'bg-brand' : 'bg-brand-mid'}`} style={{ height: `${pct}%`, minHeight: 3 }} />}
                  </div>
                  <span className="text-muted">{s.dayShort[dow]}</span>
                </div>
              );
            })}
          </div>
        </div>
      )}

      {goal && <div className={`${cardClass} p-3.5 font-bold`}>{s.linkedGoal(goal.title)}</div>}

      {editing && <HabitForm habit={habit} habits={habits} onClose={() => setEditing(false)} />}
      {typing && (
        <ValueDialog habit={habit} initial={rows.get(typing.iso)?.value ?? habit.target} onSave={(v) => write(typing.iso, v)} onClose={() => setTyping(null)} />
      )}
    </div>
  );
}
