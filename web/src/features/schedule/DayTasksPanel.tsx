// OWNER: Member 2 — tasks of today / tomorrow on the day view (contracts/today_v2.md §4).
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { dayTasks } from '@/features/today';
import { Button, Card } from '@/shared/ui';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import type { Idea } from '@/shared/types/entities';
import { tabRows, type TaskTab } from './dayFree';
import { toggleTaskRow } from './todayTasks';
import { DAY_TASKS as S } from './strings.dayFree';

export default function DayTasksPanel({ todayISO }: { todayISO: string }) {
  const ideas = useRows('ideas');
  const upsert = useUpsertRow('ideas');
  const [tab, setTab] = useState<TaskTab>('today');
  const [fromTomorrow, setFromTomorrow] = useState<Set<string>>(new Set());
  const [failed, setFailed] = useState(false);
  const rows = tabRows(dayTasks(ideas.data ?? [], todayISO), fromTomorrow, tab);

  const tick = async (i: Idea, done: boolean) => {
    setFailed(false);
    if (done && tab === 'tomorrow') setFromTomorrow((p) => new Set(p).add(i.id));
    try { await upsert.mutateAsync(toggleTaskRow(i, done)); } catch { setFailed(true); }
  };

  return (
    <section aria-label={S.title} data-testid="today-tasks">
      <Card className="space-y-2 !rounded-2xl !border-0 !shadow-none">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="text-[15px] font-bold">{S.title}</h2>
          <div className="flex gap-1 rounded-xl bg-track p-1" role="group" aria-label={S.title}>
            {(['today', 'tomorrow'] as const).map((t) => (
              <button type="button" key={t} className={`min-h-11 min-w-[54px] rounded-[10px] text-sm ${tab === t ? 'bg-surface font-bold text-brand' : 'text-muted'}`} aria-pressed={tab === t} onClick={() => setTab(t)}>{S[t]}</button>
            ))}
          </div>
          <Link to="/tasks?new=1" className="flex min-h-11 items-center text-xs text-muted">{S.add}</Link>
        </div>
        {failed && <p role="alert" className="text-xs text-red-600">{S.failed}</p>}
        {rows.length === 0 ? <p className="text-sm text-muted">{S.empty[tab]}</p> : (
          <ul className="space-y-1">
            {rows.map((i) => {
              const done = i.status === 'done';
              return (
                <li key={i.id} className="flex min-h-12 items-center gap-3">
                  <input type="checkbox" className="h-[22px] w-[22px] shrink-0 accent-brand" checked={done} disabled={upsert.isPending}
                    aria-label={done ? S.untick(i.title) : S.tick(i.title)} onChange={(e) => void tick(i, e.target.checked)} />
                  <span className={`min-w-0 flex-1 truncate text-sm ${done ? 'text-muted line-through' : ''}`}>{i.title}</span>
                  {done && <span className="text-xs text-muted">{S.doneLabel}</span>}
                </li>
              );
            })}
          </ul>
        )}
      </Card>
    </section>
  );
}
