// Member 3 — goals list (a card per goal, details on tap) + the activity log view.
import { useId, useState } from 'react';
import { ChevronDown } from 'lucide-react';
import { GoalDomainLabelAr } from '@/shared/types/enums';
import type { Goal } from '@/shared/types/entities';
import { Button, EmptyState, Spinner } from '@/shared/ui';
import { ErrorNote, ProgressBar, cardClass } from '../ideas/ui';
import ActivityLog from './ActivityLog';
import GoalForm from './GoalForm';
import { goalPayload, useActivities, useGoals, useSaveGoal, useWeeklyProgress } from './hooks';
import QuickLog from './QuickLogBar';
import { doneToday } from './quickLog';
import { strings as s } from './strings';
import { useOpenOnNew } from '../ideas/openOnNew';
import { pagesStrings as ps } from './strings.pages';
import { isComplete, progressRows } from './progress';

function GoalCard({ g, doneMin, donePages, todayMin, onEdit, onToggleActive }: { g: Goal; doneMin: number; donePages: number; todayMin: number; onEdit: () => void; onToggleActive: () => void }) {
  const [open, setOpen] = useState(false);
  const panelId = useId();
  const rows = progressRows(g, doneMin, donePages);
  return (
    <div className={`${cardClass} ${g.active ? '' : 'opacity-70'}`}>
      <button type="button" onClick={() => setOpen((v) => !v)} aria-expanded={open} aria-controls={panelId} className="flex min-h-20 w-full items-center gap-2 px-3.5 py-2 text-start">
        <span className="min-w-0 flex-1">
          <span className="flex items-center gap-2 text-[15px] font-bold">
            <span className="truncate">{g.title}</span>
            {isComplete(rows) && <span className="shrink-0 rounded-full bg-brand-light px-2 text-xs font-normal text-brand">{s.doneBadge}</span>}
          </span>
          {rows.length > 0
            ? rows.map((r) => <span key={r.kind} className="block text-[13px] text-muted">{r.kind === 'minutes' ? s.weekProgress(r.done, r.target) : ps.weekProgressPages(r.done, r.target)}</span>)
            : <span className="block text-[13px] text-muted">{s.noTarget}</span>}
        </span>
        <ChevronDown size={16} aria-hidden className={`shrink-0 text-line transition ${open ? 'rotate-180' : ''}`} />
      </button>
      {open && (
        <div id={panelId} className="space-y-2 border-t border-track px-3.5 py-2">
          <div className="flex items-center gap-2 text-xs text-muted">
            <span className={`h-3 w-3 shrink-0 rounded-full ${g.color ? '' : 'bg-brand'}`} style={g.color ? { background: g.color } : undefined} />
            {GoalDomainLabelAr[g.domain]}
          </div>
          {rows.map((r) => <ProgressBar key={r.kind} value={r.done} max={r.target} color={g.color ?? undefined} />)}
          {g.active && <QuickLog goal={g} todayMin={todayMin} />}
          <div className="flex justify-end gap-1">
            <Button variant="ghost" className="min-h-11" onClick={onEdit}>{s.edit}</Button>
            <Button variant="ghost" className="min-h-11" onClick={onToggleActive}>{g.active ? s.archive : s.restore}</Button>
          </div>
        </div>
      )}
    </div>
  );
}

export default function GoalsPage() {
  const { data: goals = [], isLoading, error } = useGoals();
  const save = useSaveGoal();
  const { done, pages: donePages } = useWeeklyProgress();
  const { data: activities = [] } = useActivities();
  const now = new Date();
  const todayAll = doneToday(activities, now);
  const [tab, setTab] = useState<'goals' | 'log'>('goals');
  const [editing, setEditing] = useState<Goal | 'new' | null>(null);
  const [showArchived, setShowArchived] = useState(false);
  // «ما أنجزته»: the achievement form of the log tab
  const [logRequest, setLogRequest] = useState(false);
  useOpenOnNew(() => { setEditing(null); setTab('log'); setLogRequest(true); });

  const list = goals.filter((g) => !g.deleted_at && (showArchived ? !g.active : g.active));
  const archivedCount = goals.filter((g) => !g.deleted_at && !g.active).length;

  const setActive = (g: Goal, active: boolean) => {
    if (!active && !window.confirm(s.confirmArchive)) return;
    save.mutate({ ...goalPayload(g), active });
  };

  return (
    <div className="mx-auto max-w-3xl space-y-3">
      {tab === 'log' ? (
        <>
          <button type="button" onClick={() => setTab('goals')} className="inline-flex min-h-11 items-center text-sm text-brand">← {s.backToGoals}</button>
          <ActivityLog newRequest={logRequest} onNewOpened={() => setLogRequest(false)} />
        </>
      ) : (
        <>
          <ErrorNote error={error ?? save.error} />
          {isLoading ? <Spinner /> : list.length === 0 ? <div className={cardClass}><EmptyState title={s.empty} hint={s.emptyHint} /></div> : (
            <ul className="space-y-2">
              {list.map((g) => (
                <li key={g.id}>
                  <GoalCard g={g} doneMin={done.get(g.id) ?? 0} donePages={donePages.get(g.id) ?? 0} todayMin={doneToday(activities, now, g.id)}
                    onEdit={() => setEditing(g)} onToggleActive={() => setActive(g, !g.active)} />
                </li>
              ))}
            </ul>
          )}
          {todayAll > 0 && <div className="px-1 text-xs text-muted" data-testid="today-total">{s.todayTotal(todayAll)}</div>}
          <div className="flex flex-wrap gap-2">
            <Button className="min-h-11 flex-1" onClick={() => setEditing('new')}>{s.add}</Button>
            <Button variant="ghost" className="min-h-11 flex-1" onClick={() => setTab('log')}>{s.tabLog}</Button>
          </div>
          {archivedCount > 0 && (
            <label className="flex min-h-11 items-center gap-2 px-1 text-[13px] text-muted"><input type="checkbox" checked={showArchived} onChange={(e) => setShowArchived(e.target.checked)} /> {s.showArchived} ({archivedCount})</label>
          )}
        </>
      )}
      {editing && <GoalForm goal={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
    </div>
  );
}
