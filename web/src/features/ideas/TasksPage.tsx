// Member 3 (phase 3b §8) — /tasks: quick tasks. Title-only add, open list (urgent → due/overdue → newest), tick, urgent, optional due date, collapsible done section.
import { Fragment, useEffect, useId, useMemo, useRef, useState } from 'react';
import { useSearchParams } from 'react-router-dom';
import { CheckCircle2, ChevronDown, Circle, Flame, Trash2 } from 'lucide-react';
import type { Idea } from '@/shared/types/entities';
import { toISODate } from '@/shared/lib/time';
import { Button, EmptyState, Spinner } from '@/shared/ui';
import { ideaPayload, useDeleteIdea, useIdeas, useSaveIdea } from './hooks';
import { doneTasks, dueState, isUrgent, newTaskPayload, openTasks, toggledPriority, toggledStatus } from './tasks';
import { ErrorNote, cardClass, fieldClass } from './ui';
import { dayLabel } from './dayLabel';
import { PrayerNameLabelAr } from '@/shared/types/enums';
import BatchTasks from './BatchTasks';
import TaskForm from './TaskForm';
import { useOpenOnNew } from './openOnNew';
import { dateParam } from './dateParam';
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
  const [open, setOpen] = useState(false);
  const panelId = useId();
  const mText = momentText(t);
  // a later date is already part of the moment text, so it is not written twice
  const dueText = due === 'overdue' ? s.taskDueOverdue(t.remind_date as string) : due === 'today' ? s.taskDueToday : due === 'later' && !mText ? dayLabel(t.remind_date as string, today) : null;
  const meta: { key: string; text: string }[] = [];
  if (urgent) meta.push({ key: 'urgent', text: s.taskUrgentBadge });
  if (mText) meta.push({ key: 'moment', text: mText });
  if (dueText) meta.push({ key: 'due', text: dueText });
  if (meta.length === 0) meta.push({ key: 'none', text: s.taskNoDue });
  const action = 'flex min-h-11 min-w-11 items-center justify-center gap-1 rounded-xl px-3 text-[13px] hover:bg-fill';
  return (
    <div className={cardClass}>
      <div className="flex min-h-20 items-center gap-1 py-2 pe-1.5 ps-3.5">
        <button type="button" onClick={() => setOpen((v) => !v)} aria-expanded={open} aria-controls={panelId} className="flex min-h-11 min-w-0 flex-1 items-center gap-2 text-start">
          <span className="min-w-0 flex-1">
            <span className={`block break-words text-[15px] font-bold ${done ? 'text-muted line-through' : ''}`}>{t.title}</span>
            {!done && (
              <span className="block text-[13px] text-muted">
                {meta.map((m, i) => <Fragment key={m.key}>{i > 0 && ' · '}<span data-testid={m.key === 'moment' ? 'task-moment' : undefined}>{m.text}</span></Fragment>)}
              </span>
            )}
          </span>
          <ChevronDown size={16} aria-hidden className={`shrink-0 text-line transition ${open ? 'rotate-180' : ''}`} />
        </button>
        <button type="button" onClick={() => onPatch(t, { status: toggledStatus(t) })} aria-pressed={done} aria-label={done ? s.taskReopen : s.taskDone} title={done ? s.taskReopen : s.taskDone}
          className={`flex h-11 w-11 shrink-0 items-center justify-center rounded-full ${done ? 'text-brand' : 'text-line hover:text-brand'}`}>
          {done ? <CheckCircle2 size={24} /> : <Circle size={24} />}
        </button>
      </div>
      {open && (
        <div id={panelId} className="flex flex-wrap items-center gap-1 border-t border-track px-2 py-1">
          <button type="button" onClick={() => onDetails(t)} className={`${action} text-brand`}>{ts.details}</button>
          {!done && (
            <>
              <button type="button" onClick={() => onPatch(t, { priority: toggledPriority(t) })} aria-pressed={urgent} className={`${action} ${urgent ? 'font-bold text-brand' : 'text-muted'}`}>
                <Flame size={16} aria-hidden />{urgent ? s.taskNotUrgent : s.taskUrgent}
              </button>
              <input type="date" dir="ltr" value={t.remind_date ?? ''} aria-label={s.taskDue} title={s.taskDue}
                onChange={(e) => onPatch(t, { remind_date: e.target.value || null })} className={`${fieldClass} !w-auto !px-2 text-[13px]`} />
              {t.remind_date && <button type="button" className={`${action} text-muted underline`} onClick={() => onPatch(t, { remind_date: null })}>{s.taskClearDue}</button>}
            </>
          )}
          <button type="button" onClick={() => onDelete(t)} aria-label={s.taskDelete} title={s.taskDelete} className={`${action} ms-auto text-muted`}><Trash2 size={16} /></button>
        </div>
      )}
    </div>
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
  const [focusRequest, setFocusRequest] = useState(false);
  useOpenOnNew(() => setFocusRequest(true));
  // the field sits under the list: focus it on arrival without moving the page
  useEffect(() => { addRef.current?.focus({ preventScroll: true }); }, []);
  // «مهمة» from the (+) menu: bring the field into view once the list has its height
  useEffect(() => {
    if (!focusRequest || isLoading) return;
    addRef.current?.focus({ preventScroll: true });
    addRef.current?.scrollIntoView({ block: 'center' });
    setFocusRequest(false);
  }, [focusRequest, isLoading]);
  const today = toISODate(new Date());
  // «+ مهمة» of a chosen day: new tasks get that date, shown under the field until the owner removes it
  const [params, setParams] = useSearchParams();
  const newDate = dateParam(params, today);
  const clearDate = () => { const rest = new URLSearchParams(params); rest.delete('date'); setParams(rest, { replace: true }); };
  const open = useMemo(() => openTasks(ideas, today), [ideas, today]);
  const done = useMemo(() => doneTasks(ideas), [ideas]);
  const groups = useMemo(() => groupTasks(open), [open]);
  const hasNamed = groups.some((g) => g.name);

  const add = () => {
    const p = newTaskPayload(title);
    if (!p) return;
    save.mutate(newDate ? { ...p, remind_date: newDate } : p, { onSuccess: () => setTitle('') });
  };
  const patch = (t: Idea, p: Partial<Idea>) => save.mutate({ ...ideaPayload(t), ...p });

  return (
    <div className="mx-auto max-w-3xl space-y-3">
      <ErrorNote error={error ?? save.error ?? del.error} />
      {isLoading ? <Spinner /> : open.length === 0 ? <div className={cardClass}><EmptyState title={s.tasksEmpty} hint={s.tasksEmptyHint} /></div> : (
        <div className="space-y-2">
          {groups.map((g) => {
            const key = g.name ?? '', isOpen = !collapsed.has(key);
            const rows = <ul className="space-y-2">{g.tasks.map((t) => <li key={t.id}><TaskRow t={t} today={today} onPatch={patch} onDelete={(x) => del.mutate(x.id)} onDetails={setDetails} /></li>)}</ul>;
            if (!hasNamed) return <div key="all">{rows}</div>;
            // a group header only folds/unfolds: ticking a task is always done on the task itself
            return (
              <section key={key || '__none'} className="space-y-2" data-testid="task-group">
                <button type="button" onClick={() => toggleGroup(key)} aria-expanded={isOpen} aria-label={g.name ? ts.groupToggle(g.name) : ts.groupNone} className="flex min-h-11 items-center gap-1 text-[13px] font-bold text-muted hover:text-brand">
                  <ChevronDown size={16} className={isOpen ? '' : '-rotate-90'} />{g.name ?? ts.groupNone}<span className="font-normal">({ts.groupCount(g.tasks.length)})</span>
                </button>
                {isOpen && rows}
              </section>
            );
          })}
          <div className="px-1 text-xs text-muted">{s.tasksOpenCount(open.length)}</div>
        </div>
      )}
      <form className="flex flex-wrap gap-2" onSubmit={(e) => { e.preventDefault(); add(); }}>
        <input ref={addRef} value={title} onChange={(e) => setTitle(e.target.value)} placeholder={s.taskAddPlaceholder} aria-label={s.taskAddPlaceholder} className={`${fieldClass} !w-auto min-w-0 flex-1`} />
        <Button type="submit" className="min-h-11" disabled={!title.trim() || save.isPending}>{s.taskAdd}</Button>
        {newDate && (
          <div className="flex w-full flex-wrap items-center gap-2 text-[13px]" data-testid="new-task-date">
            <span className="font-bold">{s.taskDueOn(newDate === today ? s.taskDueToday : dayLabel(newDate, today))}</span>
            <button type="button" onClick={clearDate} className="min-h-11 px-2 text-muted underline">{s.taskClearDue}</button>
          </div>
        )}
        <Button type="button" variant="ghost" className="min-h-11 w-full" onClick={() => setBatch(true)}>{ts.batchOpen}</Button>
      </form>
      {done.length > 0 && (
        <section>
          <button type="button" onClick={() => setShowDone((v) => !v)} aria-expanded={showDone} className="flex min-h-11 items-center gap-1 text-[13px] text-muted hover:text-brand">
            <ChevronDown size={16} className={showDone ? '' : '-rotate-90'} />{s.tasksDoneSection(done.length)}
          </button>
          {showDone && <ul className="mt-2 space-y-2">{done.map((t) => <li key={t.id}><TaskRow t={t} today={today} onPatch={patch} onDelete={(x) => del.mutate(x.id)} onDetails={setDetails} /></li>)}</ul>}
        </section>
      )}
      {details && <TaskForm task={details} onClose={() => setDetails(null)} />}
      {batch && <BatchTasks date={newDate} onClose={() => setBatch(false)} />}
    </div>
  );
}
