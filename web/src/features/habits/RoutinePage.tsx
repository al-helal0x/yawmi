// Member 3 (round M) — one routine today (/habits/routines/:id, design: Routine).
import { useEffect, useState } from 'react';
import { Link, Navigate, useNavigate, useParams } from 'react-router-dom';
import { useUpsertRow } from '@/shared/lib/useTable';
import { isoDow, toISODate } from '@/shared/lib/time';
import type { StepList, StepLog } from '@/shared/types/entities';
import { Spinner } from '@/shared/ui';
import { ErrorNote, cardClass } from '../ideas/ui';
import { useStepData } from './stepData';
import { stepLogWrite } from './stepForm';
import StepListForm from './StepListForm';
import { routineDay, routineWeek, stepItems } from './stepLogic';
import { strings } from './strings';

const s = strings.routine;
/** «06:30» → «6:30». */
const shortTime = (hhmm: string): string => hhmm.replace(/^0/, '');

/** The clock, re-read twice a minute so «بقي N دقيقة» and the date stay right. */
function useNow(): Date {
  const [now, setNow] = useState(() => new Date());
  useEffect(() => {
    const timer = window.setInterval(() => setNow(new Date()), 30_000);
    return () => window.clearInterval(timer);
  }, []);
  return now;
}

export default function RoutinePage() {
  const { id } = useParams();
  const { lists, logs, weekStart, loading, error } = useStepData();
  const list = lists.find((l) => l.id === id);
  if (loading) return <Spinner />;
  if (error) return <ErrorNote error={error} />;
  // Unknown or just deleted.
  if (!list) return <Navigate to="/habits/routines" replace />;
  return <Routine key={list.id} list={list} lists={lists} logs={logs} weekStart={weekStart} />;
}

function Routine({ list, lists, logs, weekStart }: { list: StepList; lists: readonly StepList[]; logs: readonly StepLog[]; weekStart: number }) {
  const navigate = useNavigate();
  const now = useNow();
  const save = useUpsertRow('step_logs');
  const [editing, setEditing] = useState(false);

  const todayISO = toISODate(now);
  const clock = `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
  const day = routineDay(list, logs, todayISO, clock);
  const week = routineWeek(list, logs, todayISO, weekStart);
  const items = stepItems(list);
  const current = items.find((x) => x.id === day.current);
  const write = (stepId: string, state: 'done' | 'skipped' | 'none') =>
    save.mutate(stepLogWrite(list.id, logs, stepId, todayISO, state));

  return (
    <div className="mx-auto max-w-md space-y-2.5">
      <Link to="/habits/routines" className="inline-flex min-h-11 items-center text-sm text-brand">← {s.title}</Link>
      <div className="flex items-center justify-between gap-2">
        <h1 className="min-w-0 text-[22px] font-bold">{list.title}</h1>
        <button type="button" className="min-h-11 shrink-0 rounded-xl bg-surface px-3.5 text-sm" onClick={() => setEditing(true)}>{strings.editButton}</button>
      </div>

      {!day.due ? (
        <div className={`${cardClass} p-3.5 text-muted`}>{s.notToday}</div>
      ) : current ? (
        <div className="rounded-2xl bg-brand p-4 text-white">
          <div className="text-xs">{day.left_min === null ? s.nextStep : `${s.now} · ${s.left(day.left_min)}`}</div>
          <div className="mb-2.5 text-xl font-bold">{current.title}</div>
          <div className="flex gap-2">
            <button type="button" disabled={save.isPending} onClick={() => write(current.id, 'done')}
              className="min-h-11 flex-[2] rounded-xl bg-surface font-semibold text-brand disabled:opacity-50">{s.done}</button>
            <button type="button" disabled={save.isPending} onClick={() => write(current.id, 'skipped')}
              className="min-h-11 flex-1 rounded-xl border border-white disabled:opacity-50">{s.skip}</button>
          </div>
        </div>
      ) : (
        <div className={`${cardClass} p-3.5 text-muted`}>{s.finished}</div>
      )}
      <ErrorNote error={save.error} />

      <div className={`${cardClass} p-3.5`}>
        <div className="mb-2 flex justify-between">
          <h2 className="text-[15px] font-bold">{s.steps}</h2>
          <span className="text-xs text-muted">{s.counter(day.done, day.total, shortTime(day.end))}</span>
        </div>
        <ol>
          {day.steps.map((step, i) => {
            const isCurrent = day.due && step.id === day.current;
            const circle = step.state === 'done' ? 'bg-brand text-white'
              : isCurrent ? 'border-2 border-brand bg-brand-light'
                : 'border-2 border-line text-muted';
            return (
              <li key={step.id} className="flex min-h-12 items-center gap-3">
                <span className="w-11 text-xs text-muted">{shortTime(step.at)}</span>
                <span role="img" aria-label={s.stateLabel[step.state]} className={`flex h-[26px] w-[26px] shrink-0 items-center justify-center rounded-full ${circle}`}>
                  {step.state === 'done' ? '✓' : step.state === 'skipped' ? '–' : ''}
                </span>
                <span className={`min-w-0 flex-1 ${isCurrent ? 'font-bold' : ''} ${step.state === 'skipped' ? 'text-muted' : ''}`}>{items[i].title}</span>
                {day.due && step.state !== 'none' && (
                  <button type="button" aria-label={s.undoStep(items[i].title)} disabled={save.isPending} onClick={() => write(step.id, 'none')}
                    className="min-h-11 min-w-11 text-xs text-brand disabled:opacity-50">{s.undo}</button>
                )}
                <span className="text-xs text-muted">{s.minutes(items[i].minutes)}</span>
              </li>
            );
          })}
        </ol>
      </div>

      <div className={`${cardClass} p-3.5`}>
        <div className="mb-2 flex justify-between">
          <h2 className="text-[15px] font-bold">{s.thisWeek}</h2>
          <span className="text-xs text-muted">{s.doneSteps}</span>
        </div>
        {week.length === 0 ? <div className="text-xs text-muted">{s.noWeekDays}</div> : (
          <div className="flex gap-1.5">
            {week.map((d) => (
              <div key={d.date} className="flex-1 text-center text-[11px] text-muted">
                <div className="flex h-14 items-end overflow-hidden rounded-lg bg-track">
                  {d.total > 0 && <div className="w-full bg-brand" style={{ height: `${(100 * d.done) / d.total}%` }} />}
                </div>
                <div>{s.weekDay[isoDow(new Date(`${d.date}T00:00:00`))]}</div>
                <div dir="ltr">{d.done}/{d.total}</div>
              </div>
            ))}
          </div>
        )}
      </div>

      {editing && <StepListForm list={list} lists={lists} onClose={() => setEditing(false)} onDeleted={() => navigate('/habits/routines')} />}
    </div>
  );
}
