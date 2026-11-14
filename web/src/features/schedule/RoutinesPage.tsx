// OWNER: Member 2 — weekly routine templates: per-day list, reorder (drag + arrows), toggle, edit, copy.
import { useMemo, useState } from 'react';
import { ArrowDown, ArrowUp, Copy, GripVertical, Pencil, Plus, Trash2 } from 'lucide-react';
import { Button, Card, EmptyState, PageHeader, Spinner } from '@/shared/ui';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import type { Routine } from '@/shared/types/entities';
import { BLOCK_KIND_COLORS, BlockKindLabelAr } from '@/shared/types/enums';
import { isoDow } from '@/shared/lib/time';
import { useUserSettings } from '@/features/settings/useSettings';
import RoutineForm from './RoutineForm';
import CopyDayModal from './CopyDayModal';
import { WEEKDAY_AR, describeEnd, describeStart } from './format';
import { moveItem, reorderUpdates, sortRoutines } from './routineDraft';
import { strings } from './strings';

const S = strings.routines;

export default function RoutinesPage() {
  const { settings } = useUserSettings();
  const routines = useRows('routines');
  const upsert = useUpsertRow('routines');
  const del = useSoftDelete('routines');

  const order = useMemo(() => Array.from({ length: 7 }, (_, i) => ((settings.week_start_day - 1 + i) % 7) + 1), [settings.week_start_day]);
  const [day, setDay] = useState<number>(() => isoDow(new Date()));
  const [editing, setEditing] = useState<Routine | 'new' | null>(null);
  const [copying, setCopying] = useState(false);
  const [dragId, setDragId] = useState<string | null>(null);
  const [overId, setOverId] = useState<string | null>(null);

  const all = routines.data ?? [];
  const list = useMemo(() => all.filter((r) => r.day_of_week === day).sort(sortRoutines), [all, day]);
  const counts = useMemo(() => {
    const m: Record<number, number> = {};
    all.forEach((r) => { m[r.day_of_week] = (m[r.day_of_week] ?? 0) + 1; });
    return m;
  }, [all]);

  const applyOrder = async (next: Routine[]) => {
    await Promise.all(reorderUpdates(next).map((u) => upsert.mutateAsync(u)));
  };
  const move = (from: number, to: number) => void applyOrder(moveItem(list, from, to));
  const dropOn = (targetId: string) => {
    if (dragId && dragId !== targetId) {
      const from = list.findIndex((r) => r.id === dragId);
      const to = list.findIndex((r) => r.id === targetId);
      void applyOrder(moveItem(list, from, to));
    }
    setDragId(null); setOverId(null);
  };

  if (routines.isLoading) return <Spinner />;

  return (
    <div>
      <PageHeader
        title={S.title}
        actions={
          <div className="flex gap-2">
            <Button variant="ghost" onClick={() => setCopying(true)} disabled={!list.length}><Copy size={16} className="me-1 inline" />{S.copyDay}</Button>
            <Button onClick={() => setEditing('new')}><Plus size={16} className="me-1 inline" />{S.add}</Button>
          </div>
        }
      />

      <div role="tablist" className="mb-4 flex gap-1 overflow-x-auto pb-1">
        {order.map((n) => (
          <button
            key={n} role="tab" aria-selected={n === day} onClick={() => setDay(n)}
            className={`shrink-0 rounded-xl px-3 py-2 text-sm transition ${n === day ? 'bg-brand text-white' : 'bg-surface text-ink hover:bg-brand-light'}`}
          >
            {WEEKDAY_AR[n]}{counts[n] ? <span className={`ms-1.5 text-xs ${n === day ? 'text-white/80' : 'text-muted'}`}>{counts[n]}</span> : null}
          </button>
        ))}
      </div>

      {list.length === 0 ? (
        <Card><EmptyState title={S.empty} hint={S.emptyHint} /><div className="pb-2 text-center"><Button onClick={() => setEditing('new')}>{S.add}</Button></div></Card>
      ) : (
        <ul className="space-y-2">
          {list.map((r, i) => {
            const color = r.color ?? BLOCK_KIND_COLORS[r.kind];
            return (
              <li
                key={r.id}
                draggable
                onDragStart={() => setDragId(r.id)}
                onDragOver={(e) => { e.preventDefault(); setOverId(r.id); }}
                onDrop={() => dropOn(r.id)}
                onDragEnd={() => { setDragId(null); setOverId(null); }}
                className={`flex items-center gap-2 rounded-xl border bg-surface p-3 shadow-sm ${overId === r.id && dragId !== r.id ? 'border-brand' : 'border-slate-100'} ${dragId === r.id ? 'opacity-50' : ''} ${r.active ? '' : 'opacity-60'}`}
              >
                <span title={S.drag} className="cursor-grab text-muted"><GripVertical size={18} aria-hidden /></span>
                <span className="h-10 w-1.5 shrink-0 rounded-full" style={{ background: color }} aria-hidden />
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="truncate font-medium">{r.title}</span>
                    <span className="rounded-full bg-canvas px-2 py-0.5 text-xs text-muted">{BlockKindLabelAr[r.kind]}</span>
                  </div>
                  <div className="mt-0.5 text-xs text-muted">{S.startLabel}: {describeStart(r)} · {S.endLabel}: {describeEnd(r)}</div>
                </div>
                <label className="flex cursor-pointer items-center" title={S.toggle}>
                  <input type="checkbox" className="h-4 w-4 accent-brand" checked={r.active} aria-label={`${S.toggle}: ${r.title}`}
                    onChange={(e) => upsert.mutate({ id: r.id, active: e.target.checked })} />
                </label>
                <div className="flex items-center">
                  <button aria-label={S.moveUp} disabled={i === 0} onClick={() => move(i, i - 1)} className="rounded-lg p-1.5 text-muted hover:bg-slate-100 disabled:opacity-30"><ArrowUp size={16} /></button>
                  <button aria-label={S.moveDown} disabled={i === list.length - 1} onClick={() => move(i, i + 1)} className="rounded-lg p-1.5 text-muted hover:bg-slate-100 disabled:opacity-30"><ArrowDown size={16} /></button>
                  <button aria-label={S.edit} onClick={() => setEditing(r)} className="rounded-lg p-1.5 text-muted hover:bg-slate-100"><Pencil size={16} /></button>
                  <button aria-label={S.delete} onClick={() => { if (window.confirm(S.confirmDelete(r.title))) del.mutate(r.id); }} className="rounded-lg p-1.5 text-red-600 hover:bg-red-50"><Trash2 size={16} /></button>
                </div>
              </li>
            );
          })}
        </ul>
      )}

      {editing && <RoutineForm routine={editing === 'new' ? undefined : editing} defaultDay={day} onClose={() => setEditing(null)} />}
      {copying && <CopyDayModal fromDay={day} source={list} order={order} onClose={() => setCopying(false)} />}
    </div>
  );
}
