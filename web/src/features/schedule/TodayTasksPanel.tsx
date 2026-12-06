// OWNER: Member 2 — compact «مهام اليوم» panel on the day view (contract §8). Tasks are `ideas` rows with kind='task', read/written via the data layer only.
import { useMemo, useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { Card } from '@/shared/ui';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import { inputClass } from './formControls';
import { dueState, isOpenTask, isUrgent, newTaskRow, pressingCount, todayTasks, toggleTaskRow } from './todayTasks';
import { tk } from './strings.tasks';

const VISIBLE = 6;

export default function TodayTasks({ todayISO }: { todayISO: string }) {
  const ideas = useRows('ideas');
  const upsert = useUpsertRow('ideas');
  const [title, setTitle] = useState('');
  const [ticked, setTicked] = useState<Set<string>>(new Set());
  const [expanded, setExpanded] = useState(false);
  const [failed, setFailed] = useState(false);

  const all = ideas.data ?? [];
  const list = useMemo(() => todayTasks(all, todayISO, ticked), [all, todayISO, ticked]);
  const openCount = useMemo(() => all.filter(isOpenTask).length, [all]);
  const pressing = useMemo(() => pressingCount(all, todayISO), [all, todayISO]);
  const shown = expanded ? list : list.slice(0, VISIBLE);

  const add = async (e: FormEvent) => {
    e.preventDefault();
    const row = newTaskRow(title);
    if (!row) return;
    setFailed(false);
    try { await upsert.mutateAsync(row); setTitle(''); } catch { setFailed(true); }
  };
  const tick = async (i: (typeof all)[number], done: boolean) => {
    setFailed(false);
    try {
      await upsert.mutateAsync(toggleTaskRow(i, done));
      setTicked((s) => new Set(s).add(i.id));
    } catch { setFailed(true); }
  };

  return (
    <Card className="space-y-3" >
      <section aria-label={tk.title} data-testid="today-tasks" className="space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="font-medium">{tk.title}{pressing > 0 && <span className="ms-2 rounded-full bg-red-50 px-2 py-0.5 text-xs text-red-700">{tk.pressing(pressing)}</span>}</h2>
          <Link to="/tasks" className="text-xs text-brand hover:underline">{openCount > 0 ? tk.all(openCount) : tk.allShort}</Link>
        </div>

        <form onSubmit={add} className="flex gap-2">
          <input className={inputClass} aria-label={tk.addLabel} placeholder={tk.placeholder} value={title} onChange={(e) => setTitle(e.target.value)} />
          <button type="submit" disabled={!title.trim() || upsert.isPending} className="shrink-0 rounded-xl bg-brand px-3 py-2 text-sm text-white disabled:opacity-50">{tk.add}</button>
        </form>
        {failed && <p role="alert" className="text-xs text-red-600">{tk.failed}</p>}

        {list.length === 0 ? (
          <p className="text-sm text-muted">{tk.empty}</p>
        ) : (
          <ul className="space-y-1">
            {shown.map((i) => {
              const done = i.status === 'done';
              const due = dueState(i, todayISO);
              return (
                <li key={i.id} className="flex items-center gap-2 rounded-lg px-1 py-1 hover:bg-canvas">
                  <input type="checkbox" className="h-4 w-4 shrink-0 accent-brand" checked={done} disabled={upsert.isPending}
                    aria-label={done ? tk.untick(i.title) : tk.tick(i.title)} onChange={(e) => void tick(i, e.target.checked)} />
                  <span className={`min-w-0 flex-1 truncate text-sm ${done ? 'text-muted line-through' : ''}`}>{i.title}</span>
                  {!done && isUrgent(i) && <span className="shrink-0 rounded-full bg-red-50 px-2 py-0.5 text-xs text-red-700">{tk.urgent}</span>}
                  {!done && due === 'overdue' && <span className="shrink-0 rounded-full bg-amber-50 px-2 py-0.5 text-xs text-amber-800">{tk.overdue}</span>}
                  {!done && due === 'today' && <span className="shrink-0 rounded-full bg-brand-light px-2 py-0.5 text-xs">{tk.dueToday}</span>}
                  {!done && due === 'later' && <span className="shrink-0 text-xs text-muted tabular-nums" dir="ltr">{i.remind_date}</span>}
                </li>
              );
            })}
          </ul>
        )}
        {list.length > VISIBLE && (
          <button type="button" className="text-xs text-brand hover:underline" onClick={() => setExpanded((v) => !v)}>
            {expanded ? tk.less : tk.more(list.length - VISIBLE)}
          </button>
        )}
      </section>
    </Card>
  );
}
