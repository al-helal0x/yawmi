// Member 3 — goals list with weekly progress bars + the activity log tab.
import { useState } from 'react';
import { GoalDomainLabelAr } from '@/shared/types/enums';
import type { Goal } from '@/shared/types/entities';
import { Button, Card, EmptyState, PageHeader, Spinner } from '@/shared/ui';
import { ErrorNote, Chip, ProgressBar } from '../ideas/ui';
import ActivityLog from './ActivityLog';
import GoalForm from './GoalForm';
import { goalPayload, useActivities, useGoals, useSaveGoal, useWeeklyProgress } from './hooks';
import QuickLog from './QuickLogBar';
import { doneToday } from './quickLog';
import { strings as s } from './strings';
import { useOpenOnNew } from '../ideas/openOnNew';
import { pagesStrings as ps } from './strings.pages';
import { isComplete, progressRows } from './progress';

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
    <div className="mx-auto max-w-3xl space-y-4">
      <PageHeader title={s.title} actions={tab === 'goals' && <Button onClick={() => setEditing('new')}>{s.add}</Button>} />
      <div className="flex gap-2" role="tablist">
        <Chip active={tab === 'goals'} onClick={() => setTab('goals')}>{s.tabGoals}</Chip>
        <Chip active={tab === 'log'} onClick={() => setTab('log')}>{s.tabLog}</Chip>
      </div>

      {tab === 'log' ? <ActivityLog newRequest={logRequest} onNewOpened={() => setLogRequest(false)} /> : (
        <>
          <ErrorNote error={error ?? save.error} />
          {isLoading ? <Spinner /> : (
            <>
              {todayAll > 0 && <div className="text-sm font-medium text-brand" data-testid="today-total">{s.todayTotal(todayAll)}</div>}
              {archivedCount > 0 && (
                <label className="flex items-center gap-2 text-sm text-muted"><input type="checkbox" checked={showArchived} onChange={(e) => setShowArchived(e.target.checked)} /> {s.showArchived} ({archivedCount})</label>
              )}
              {list.length === 0 ? <EmptyState title={s.empty} hint={s.emptyHint} /> : (
                <ul className="space-y-3">
                  {list.map((g) => {
                    const d = done.get(g.id) ?? 0;
                    const dp = donePages.get(g.id) ?? 0;
                    const rows = progressRows(g, d, dp);
                    const complete = isComplete(rows);
                    return (
                      <li key={g.id}>
                        <Card className={g.active ? '' : 'opacity-70'}>
                          <div className="flex items-start justify-between gap-2">
                            <div className="min-w-0">
                              <div className="flex items-center gap-2 font-medium">
                                <span className="h-3 w-3 shrink-0 rounded-full" style={{ background: g.color ?? '#0f766e' }} />
                                <span className="truncate">{g.title}</span>
                                {complete && <span className="rounded-full bg-green-100 px-2 text-xs text-green-700">{s.doneBadge}</span>}
                              </div>
                              <div className="mt-0.5 text-xs text-muted">{GoalDomainLabelAr[g.domain]}</div>
                            </div>
                            <div className="flex shrink-0 gap-1">
                              <Button variant="ghost" onClick={() => setEditing(g)}>{s.edit}</Button>
                              <Button variant="ghost" onClick={() => setActive(g, !g.active)}>{g.active ? s.archive : s.restore}</Button>
                            </div>
                          </div>
                          <div className="mt-3 space-y-1">
                            {rows.length > 0 ? rows.map((r) => (
                              <div key={r.kind} className="space-y-1">
                                <ProgressBar value={r.done} max={r.target} color={g.color ?? '#0f766e'} />
                                <div className="text-xs text-muted">{r.kind === 'minutes' ? s.weekProgress(r.done, r.target) : ps.weekProgressPages(r.done, r.target)}</div>
                              </div>
                            )) : <div className="text-xs text-muted">{s.noTarget}</div>}
                          </div>
                          {g.active && <QuickLog goal={g} todayMin={doneToday(activities, now, g.id)} />}
                        </Card>
                      </li>
                    );
                  })}
                </ul>
              )}
            </>
          )}
        </>
      )}
      {editing && <GoalForm goal={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
    </div>
  );
}
