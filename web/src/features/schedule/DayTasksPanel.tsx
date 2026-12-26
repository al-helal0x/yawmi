// OWNER: Member 2 — tasks of any day on the day view (contracts/today_v2.md §4).
import { useState } from 'react';
import { ChevronLeft, ChevronRight } from 'lucide-react';
import { Link } from 'react-router-dom';
import { Button, Card } from '@/shared/ui';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import type { Idea } from '@/shared/types/entities';
import { addDaysISO } from './dates';
import { dayRows } from './dayFree';
import { dayKey, pickDay, selectedDay } from './dayPick';
import { formatDayLabel } from './format';
import { toggleTaskRow } from './todayTasks';
import { DAY_TASKS as S } from './strings.dayFree';

export default function DayTasksPanel({ todayISO }: { todayISO: string }) {
  const ideas = useRows('ideas');
  const upsert = useUpsertRow('ideas');
  const [picked, setPicked] = useState<string | null>(null);
  const [picking, setPicking] = useState(false);
  const dayISO = selectedDay(picked, todayISO);
  const tab = dayKey(dayISO, todayISO);
  const [failed, setFailed] = useState(false);
  const rows = dayRows(ideas.data ?? [], dayISO, todayISO);
  const choose = (value: string) => setPicked((p) => pickDay(p, value, todayISO));

  const tick = async (i: Idea, done: boolean) => {
    setFailed(false);
    try { await upsert.mutateAsync(toggleTaskRow(i, done)); } catch { setFailed(true); }
  };

  return (
    <section aria-label={S.title} data-testid="today-tasks">
      <Card className="space-y-2 !rounded-2xl !border-0 !shadow-none">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="text-[15px] font-bold">{S.title}</h2>
          <Link to={tab === 'today' ? '/tasks?new=1' : `/tasks?new=1&date=${dayISO}`} className="flex min-h-11 items-center text-xs text-muted">{S.add}</Link>
        </div>
        <div className="flex gap-1 rounded-xl bg-track p-1" role="group" aria-label={S.title}>
          {(['today', 'tomorrow', 'other'] as const).map((k) => (
            <button type="button" key={k} className={`min-h-11 flex-1 rounded-[10px] text-sm ${tab === k ? 'bg-surface font-bold text-brand' : 'text-muted'}`}
              aria-pressed={tab === k} aria-expanded={k === 'other' ? picking : undefined}
              onClick={() => {
                if (k === 'other') { setPicking((v) => !v); return; }
                setPicking(false);
                setPicked(k === 'today' ? null : addDaysISO(todayISO, 1));
              }}>{S[k]}</button>
          ))}
        </div>
        {picking && (
          <input type="date" className="min-h-11 w-full rounded-[10px] bg-track px-3 text-sm" aria-label={S.pick}
            min={todayISO} value={dayISO} onChange={(e) => choose(e.target.value)} />
        )}
        <div className="flex items-center justify-between gap-2">
          <button type="button" className="flex h-11 w-11 items-center justify-center rounded-[10px] text-muted disabled:opacity-30"
            aria-label={S.prev} disabled={dayISO === todayISO} onClick={() => choose(addDaysISO(dayISO, -1))}>
            <ChevronRight size={20} aria-hidden />
          </button>
          <p className="text-sm font-bold" aria-live="polite">{formatDayLabel(dayISO)}</p>
          <button type="button" className="flex h-11 w-11 items-center justify-center rounded-[10px] text-muted"
            aria-label={S.next} onClick={() => choose(addDaysISO(dayISO, 1))}>
            <ChevronLeft size={20} aria-hidden />
          </button>
        </div>
        {failed && <p role="alert" className="text-xs text-red-600">{S.failed}</p>}
        {rows.length === 0 ? <p className="text-sm text-muted">{S.empty[tab]}</p> : (
          <ul className="space-y-1">
            {rows.map(({ task: i, done, early }) => (
                <li key={i.id} className="flex min-h-12 items-center gap-3">
                  <input type="checkbox" className="h-[22px] w-[22px] shrink-0 accent-brand" checked={done} disabled={upsert.isPending}
                    aria-label={done ? S.untick(i.title) : S.tick(i.title)} onChange={(e) => void tick(i, e.target.checked)} />
                  <span className={`min-w-0 flex-1 truncate text-sm ${done ? 'text-muted line-through' : ''}`}>{i.title}</span>
                  {done && <span className="text-xs text-muted">{early ? S.earlyLabel : S.doneLabel}</span>}
                </li>
            ))}
          </ul>
        )}
      </Card>
    </section>
  );
}
