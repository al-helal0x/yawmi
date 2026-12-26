// Member 3 (phase 3b §8) — /tasks: quick tasks. Title-only add, open list (urgent → due/overdue → newest), tick, urgent, optional due date, collapsible done section.
import { useMemo, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { CheckCircle2, ChevronDown, ChevronLeft, Circle, Flame, Trash2 } from 'lucide-react';
import type { Idea } from '@/shared/types/entities';
import { toISODate } from '@/shared/lib/time';
import { Button, Card, EmptyState, PageHeader, Spinner } from '@/shared/ui';
import { ideaPayload, useDeleteIdea, useIdeas, useSaveIdea } from './hooks';
import { doneTasks, dueState, isUrgent, newTaskPayload, openTasks, toggledPriority, toggledStatus } from './tasks';
import { ErrorNote, fieldClass } from './ui';
import { PrayerNameLabelAr } from '@/shared/types/enums';
import BatchTasks from './BatchTasks';
import TaskForm from './TaskForm';
import { useOpenOnNew } from './openOnNew';
import { draftOf, groupTasks } from './taskMoment';
import { tasksStrings as ts } from './strings.tasks';
import { strings as s } from './strings';

/** short neutral text of the task's moment (exact time / after a prayer / a date), or null */
function momentText(t: Idea): string | null {
  const d = draftOf(t);
  if (d.choice === 'at') return ts.momentAt(new Date(t.remind_at as string).toLocaleString('ar', { weekday: 'short', day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }));
  if (d.choice === 'prayer') return ts.momentPrayer(PrayerNameLabelAr[d.prayer], t.remind_offset_min ?? 0) + (d.date ? ` · ${d.date}` : '');
  return null;
}

function TaskRow({ t, today, onPatch, onDelete, onDetails }: { t: Idea; today: string; onPatch: (t: Idea, p: Partial<Idea>) => void; onDelete: (t: Idea) => void; onDetails: (t: Idea) => void }) {
  const done = t.status === 'done', urgent = isUrgent(t), due = dueState(t, today);
  const mText = momentText(t);
  const dueText = due === 'overdue' ? s.taskDueOverdue(t.remind_date as string) : due === 'today' ? s.taskDueToday : due === 'later' ? s.taskDueOn(t.remind_date as string) : null;
  return (
    <Card className={urgent && !done ? 'border-s-4 !border-s-red-500' : ''}>
      <div className="flex items-start gap-2">
        <button type="button" onClick={() => onPatch(t, { status: toggledStatus(t) })} aria-pressed={done} aria-label={done ? s.taskReopen : s.taskDone} title={done ? s.taskReopen : s.taskDone}
          className={`mt-0.5 shrink-0 rounded-full ${done ? 'text-brand' : 'text-slate-300 hover:text-brand'}`}>
          {done ? <CheckCircle2 size={24} /> : <Circle size={24} />}
        </button>
        <div className="min-w-0 flex-1">
          <div className={`break-words font-medium ${done ? 'text-muted line-through' : ''}`}>{t.title}</div>
          {!done && (
            <div className="mt-1 flex flex-wrap items-center gap-2 text-xs">
              {urgent && <span className="rounded-full bg-red-100 px-2 py-0.5 text-red-700">{s.taskUrgentBadge}</span>}
              {mText && <span className="text-muted" data-testid="task-moment">{mText}</span>}
              {dueText && <span className={due === 'overdue' ? 'text-red-600' : due === 'today' ? 'text-amber-600' : 'text-muted'}>{dueText}</span>}
              <label className="flex items-center gap-1 text-muted">
                <span className="sr-only">{s.taskDue}</span>
                <input type="date" dir="ltr" value={t.remind_date ?? ''} aria-label={s.taskDue} title={s.taskDue}
                  onChange={(e) => onPatch(t, { remind_date: e.target.value || null })} className={`${fieldClass} !w-auto !px-2 !py-0.5 text-xs`} />
              </label>
              {t.remind_date && <button type="button" className="text-muted underline" onClick={() => onPatch(t, { remind_date: null })}>{s.taskClearDue}</button>}
            </div>
          )}
        </div>
        <div className="flex shrink-0 items-center gap-1">
          <button type="button" onClick={() => onDetails(t)} className="rounded-lg px-2 py-1 text-xs text-brand hover:bg-slate-100">{ts.details}</button>
          {!done && (
            <button type="button" onClick={() => onPatch(t, { priority: toggledPriority(t) })} aria-pressed={urgent} aria-label={urgent ? s.taskNotUrgent : s.taskUrgent} title={urgent ? s.taskNotUrgent : s.taskUrgent}
              className={`rounded-lg p-1.5 hover:bg-slate-100 ${urgent ? 'text-red-500' : 'text-slate-300'}`}><Flame size={18} /></button>
          )}
          <button type="button" onClick={() => onDelete(t)} aria-label={s.taskDelete} title={s.taskDelete} className="rounded-lg p-1.5 text-slate-300 hover:bg-slate-100 hover:text-red-500"><Trash2 size={16} /></button>
        </div>
      </div>
    </Card>
  );
}

export default function TasksPage() {
  const { data: ideas = [], isLoading, error } = useIdeas();
  const save = useSaveIdea();
  const del = useDeleteIdea();
  const [title, setTitle] = useState('');
  const [showDone, setShowDone] = useState(false);
  const [details, setDetails] = useState<Idea | null>(null);
  const [batch, setBatch] = useState(false);
  const [collapsed, setCollapsed] = useState<Set<string>>(new Set());
  const toggleGroup = (name: string) => setCollapsed((c) => { const n = new Set(c); if (n.has(name)) n.delete(name); else n.add(name); return n; });
  const addRef = useRef<HTMLInputElement>(null);
  useOpenOnNew(() => addRef.current?.focus());
  const today = toISODate(new Date());
  const open = useMemo(() => openTasks(ideas, today), [ideas, today]);
  const done = useMemo(() => doneTasks(ideas), [ideas]);
  const groups = useMemo(() => groupTasks(open), [open]);
  const hasNamed = groups.some((g) => g.name);

  const add = () => {
    const p = newTaskPayload(title);
    if (!p) return;
    save.mutate(p, { onSuccess: () => setTitle('') });
  };
  const patch = (t: Idea, p: Partial<Idea>) => save.mutate({ ...ideaPayload(t), ...p });

  return (
    <div className="mx-auto max-w-3xl space-y-4">
      <PageHeader title={s.tasksTitle} actions={<Link to="/ideas" className="flex items-center gap-1 text-sm text-brand">{s.title}<ChevronLeft size={14} /></Link>} />
      <form className="flex gap-2" onSubmit={(e) => { e.preventDefault(); add(); }}>
        <input ref={addRef} value={title} onChange={(e) => setTitle(e.target.value)} placeholder={s.taskAddPlaceholder} aria-label={s.taskAddPlaceholder} autoFocus className={`${fieldClass} flex-1`} />
        <Button type="submit" disabled={!title.trim() || save.isPending}>{s.taskAdd}</Button>
        <Button type="button" variant="ghost" onClick={() => setBatch(true)}>{ts.batchOpen}</Button>
      </form>
      <ErrorNote error={error ?? save.error ?? del.error} />
      {isLoading ? <Spinner /> : open.length === 0 ? <EmptyState title={s.tasksEmpty} hint={s.tasksEmptyHint} /> : (
        <>
          <div className="text-xs text-muted">{s.tasksOpenCount(open.length)}</div>
          {groups.map((g) => {
            const key = g.name ?? '', isOpen = !collapsed.has(key);
            const rows = <ul className="space-y-2">{g.tasks.map((t) => <li key={t.id}><TaskRow t={t} today={today} onPatch={patch} onDelete={(x) => del.mutate(x.id)} onDetails={setDetails} /></li>)}</ul>;
            if (!hasNamed) return <div key="all">{rows}</div>;
            // a group header only folds/unfolds: ticking a task is always done on the task itself
            return (
              <section key={key || '__none'} className="space-y-2" data-testid="task-group">
                <button type="button" onClick={() => toggleGroup(key)} aria-expanded={isOpen} aria-label={g.name ? ts.groupToggle(g.name) : ts.groupNone} className="flex items-center gap-1 text-sm font-medium text-muted hover:text-brand">
                  <ChevronDown size={16} className={isOpen ? '' : '-rotate-90'} />{g.name ?? ts.groupNone}<span className="text-xs font-normal">({ts.groupCount(g.tasks.length)})</span>
                </button>
                {isOpen && rows}
              </section>
            );
          })}
        </>
      )}
      {done.length > 0 && (
        <section>
          <button type="button" onClick={() => setShowDone((v) => !v)} aria-expanded={showDone} className="flex items-center gap-1 text-sm text-muted hover:text-brand">
            <ChevronDown size={16} className={showDone ? '' : '-rotate-90'} />{s.tasksDoneSection(done.length)}
          </button>
          {showDone && <ul className="mt-2 space-y-2">{done.map((t) => <li key={t.id}><TaskRow t={t} today={today} onPatch={patch} onDelete={(x) => del.mutate(x.id)} onDetails={setDetails} /></li>)}</ul>}
        </section>
      )}
      {details && <TaskForm task={details} onClose={() => setDetails(null)} />}
      {batch && <BatchTasks onClose={() => setBatch(false)} />}
    </div>
  );
}
