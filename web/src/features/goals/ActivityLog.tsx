// Member 3 — activity log grouped by day + manual add/edit of achievements.
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useEffect, useMemo, useState } from 'react';
import { GoalDomainLabelAr, ActivityStatusLabelAr, ActivityStatusValues, type ActivityStatus, type GoalDomain } from '@/shared/types/enums';
import type { Activity } from '@/shared/types/entities';
import { toISODate } from '@/shared/lib/time';
import { Button, EmptyState, Input, Spinner } from '@/shared/ui';
import { ErrorNote, Modal, Select, Textarea, cardClass, fmtDate, fmtMinutes, fmtTime, fromLocalInput, toLocalInput } from '../ideas/ui';
import { activityPayload, useActivities, useDeleteActivity, useGoals, useSaveActivity } from './hooks';
import { strings as s } from './strings';
import { pagesStrings as ps } from './strings.pages';
import { parseQuickPages } from './quickLog';
import { usesPages } from './pace';

export function groupByDay(acts: Activity[]): { day: string; items: Activity[]; doneMin: number }[] {
  const map = new Map<string, Activity[]>();
  for (const a of acts) {
    if (a.deleted_at) continue;
    const k = toISODate(new Date(a.started_at));
    map.set(k, [...(map.get(k) ?? []), a]);
  }
  return [...map.entries()].sort((a, b) => b[0].localeCompare(a[0])).map(([day, items]) => ({
    day, items: items.sort((x, y) => y.started_at.localeCompare(x.started_at)),
    doneMin: items.filter((i) => i.status === 'done').reduce((n, i) => n + i.duration_min, 0),
  }));
}

export default function ActivityLog({ newRequest = false, onNewOpened }: { newRequest?: boolean; onNewOpened?: () => void }) {
  const { data: acts = [], isLoading, error } = useActivities();
  const del = useDeleteActivity();
  const [editing, setEditing] = useState<Activity | 'new' | null>(null);
  const groups = useMemo(() => groupByDay(acts), [acts]);
  useEffect(() => {
    if (!newRequest) return;
    setEditing('new');
    onNewOpened?.();
  }, [newRequest, onNewOpened]);

  return (
    <div className="space-y-3">
      <div className="flex justify-end"><Button className="min-h-11" onClick={() => setEditing('new')}>{s.logActivity}</Button></div>
      <ErrorNote error={error ?? del.error} />
      {isLoading ? <Spinner /> : groups.length === 0 ? <div className={cardClass}><EmptyState title={s.logEmpty} hint={s.logEmptyHint} /></div> : groups.map((g) => (
        <section key={g.day} className="space-y-2">
          <div className="flex items-baseline justify-between px-1 text-[13px]"><h3 className="text-[15px] font-bold">{fmtDate(`${g.day}T12:00:00`)}</h3><span className="text-muted">{s.dayTotal(fmtMinutes(g.doneMin))}</span></div>
          <ul className="space-y-2">
            {g.items.map((a) => (
              <li key={a.id}>
                <div className={`${cardClass} flex min-h-20 items-center justify-between gap-2 py-2 pe-1.5 ps-3.5`}>
                  <button type="button" className="min-h-11 min-w-0 flex-1 text-start" onClick={() => setEditing(a)}>
                    <div className="truncate text-[15px] font-bold">{a.title}</div>
                    <div className="text-[13px] text-muted">{fmtTime(a.started_at)} · {fmtMinutes(a.duration_min)} · {GoalDomainLabelAr[a.domain]} · {ActivityStatusLabelAr[a.status]}</div>
                  </button>
                  <Button variant="ghost" className="min-h-11" onClick={() => { if (window.confirm(s.confirmDelete)) del.mutate(a.id); }}>{s.delete}</Button>
                </div>
              </li>
            ))}
          </ul>
        </section>
      ))}
      {editing && <ActivityForm activity={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
    </div>
  );
}

function ActivityForm({ activity, onClose }: { activity?: Activity; onClose: () => void }) {
  const save = useSaveActivity();
  const { data: goals = [] } = useGoals();
  const opened = useOpenedRev(activity);
  const [title, setTitle] = useState(activity?.title ?? '');
  const [goalId, setGoalId] = useState(activity?.goal_id ?? '');
  const [domain, setDomain] = useState<GoalDomain>(activity?.domain ?? 'other');
  const [started, setStarted] = useState(toLocalInput(activity?.started_at ?? new Date().toISOString()));
  const [duration, setDuration] = useState(String(activity?.duration_min ?? 30));
  const [status, setStatus] = useState<ActivityStatus>(activity?.status ?? 'done');
  const [notes, setNotes] = useState(activity?.notes ?? '');
  const [pages, setPages] = useState(activity?.pages ? String(activity.pages) : '');
  const linked = goals.find((x) => x.id === goalId);
  const showPages = !!linked && usesPages(linked);
  const [err, setErr] = useState('');

  const onGoal = (id: string) => {
    setGoalId(id);
    const g = goals.find((x) => x.id === id);
    if (g) { setDomain(g.domain); if (!title.trim()) setTitle(g.title); }
  };

  const submit = () => {
    const iso = fromLocalInput(started);
    const d = Number(duration);
    if (!title.trim()) return setErr(s.titleRequired);
    if (!iso) return setErr(s.dateInvalid);
    if (!Number.isInteger(d) || d <= 0) return setErr(s.durationInvalid);
    const pg = showPages ? parseQuickPages(pages) : { ok: true, pages: activity?.pages ?? null };
    if (!pg.ok) return setErr(ps.pagesInvalid);
    const row = activity ? activityPayload(activity) : { event_id: null };
    save.mutate({ ...row, ...opened, title: title.trim(), goal_id: goalId || null, domain, started_at: iso, duration_min: d, status, notes: notes.trim() || null, pages: pg.pages },
      { onSuccess: onClose, onError: (e) => setErr(e instanceof Error ? e.message : String(e)) });
  };

  return (
    <Modal title={activity ? s.logEdit : s.logNew} onClose={onClose}>
      <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); submit(); }}>
        <Select label={s.aGoal} value={goalId} onChange={(e) => onGoal(e.target.value)}>
          <option value="">{s.aNoGoal}</option>
          {goals.filter((g) => !g.deleted_at && (g.active || g.id === goalId)).map((g) => <option key={g.id} value={g.id}>{g.title}</option>)}
        </Select>
        <Input label={s.aTitle} value={title} onChange={(e) => setTitle(e.target.value)} autoFocus />
        <div className="grid grid-cols-2 gap-3">
          <Select label={s.fDomain} value={domain} onChange={(e) => setDomain(e.target.value as GoalDomain)} disabled={!!goalId}>
            {(Object.keys(GoalDomainLabelAr) as GoalDomain[]).map((d) => <option key={d} value={d}>{GoalDomainLabelAr[d]}</option>)}
          </Select>
          <Select label={s.aStatus} value={status} onChange={(e) => setStatus(e.target.value as ActivityStatus)}>
            {ActivityStatusValues.map((v) => <option key={v} value={v}>{ActivityStatusLabelAr[v]}</option>)}
          </Select>
          <Input label={s.aStarted} type="datetime-local" value={started} onChange={(e) => setStarted(e.target.value)} />
          <Input label={s.aDuration} type="number" min={1} value={duration} onChange={(e) => setDuration(e.target.value)} />
        </div>
        {showPages && <Input label={ps.aPages} type="number" min={0} inputMode="numeric" value={pages} onChange={(e) => setPages(e.target.value)} />}
        <Textarea label={s.aNotes} rows={2} value={notes} onChange={(e) => setNotes(e.target.value)} />
        <ErrorNote error={err || null} />
        <div className="flex justify-end gap-2">
          <Button type="button" variant="ghost" className="min-h-11" onClick={onClose}>{s.cancel}</Button>
          <Button type="submit" className="min-h-11" disabled={save.isPending}>{s.save}</Button>
        </div>
      </form>
    </Modal>
  );
}
