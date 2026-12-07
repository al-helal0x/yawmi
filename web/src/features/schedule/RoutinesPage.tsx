// OWNER: Member 2 — weekly routine templates: per-day list, reorder (drag + arrows), toggle, edit, copy.
// Phase 3 (half B1): a routine is ONE entity shown on each weekday it runs; shows weekday overrides, trip margin/route and "planned / average" (rule L). All maths comes from the engine.
import { useMemo, useState } from 'react';
import { ArrowDown, ArrowUp, CalendarDays, Copy, GripVertical, Pencil, Plus, Trash2 } from 'lucide-react';
import { Button, Card, EmptyState, PageHeader, Spinner } from '@/shared/ui';
import { useRows, useSoftDelete } from '@/shared/lib/useTable';
import { useUpdateRow } from './useUpdateRow';
import type { Routine } from '@/shared/types/entities';
import { BLOCK_KIND_COLORS, BlockKindLabelAr } from '@/shared/types/enums';
import { isoDow, toISODate } from '@/shared/lib/time';
import { usePrayerTimes } from '@/features/prayer/usePrayerTimes';
import { useUserSettings } from '@/features/settings/useSettings';
import RoutineForm from './RoutineForm';
import CopyDayModal from './CopyDayModal';
import { WEEKDAY_AR, describeEnd, describeStart, formatClock } from './format';
import { nextDateForWeekday } from './dates';
import { dayOverrideOf, effectiveMarginMin, effectiveRoutine, planVsAverage, routineAppliesOn, routineDays } from './engine/phase3';
import { moveItem, reorderUpdates, sortRoutines } from './routineDraft';
import { LEG_SIDES, legIdsOf, legsOf, withoutLegs } from './routineTrips';
import { strings } from './strings';
import { p3 } from './strings.routinesP3';

const S = strings.routines;
const P = p3.page;
const TC = p3.trips.card;

export default function RoutinesPage() {
  const { settings } = useUserSettings();
  const routines = useRows('routines');
  const events = useRows('events');
  const places = useRows('places');
  const upsert = useUpdateRow('routines'); // partial changes of an existing row: UPDATE ... WHERE id, never a partial upsert
  const del = useSoftDelete('routines');

  const order = useMemo(() => Array.from({ length: 7 }, (_, i) => ((settings.week_start_day - 1 + i) % 7) + 1), [settings.week_start_day]);
  const [day, setDay] = useState<number>(() => isoDow(new Date()));
  const [editing, setEditing] = useState<{ routine?: Routine; mode: 'all' | 'dayOnly' } | null>(null);
  const [copying, setCopying] = useState(false);
  const [dragId, setDragId] = useState<string | null>(null);
  const [overId, setOverId] = useState<string | null>(null);

  const everyRow = routines.data ?? [];
  // Rule T (§3b): trip legs are never separate entities of this list — they are shown nested in their routine's card and saved/deleted with it.
  const all = useMemo(() => withoutLegs(everyRow), [everyRow]);
  const list = useMemo(() => all.filter((r) => routineDays(r).includes(day)).sort(sortRoutines), [all, day]);
  const counts = useMemo(() => {
    const m: Record<number, number> = {};
    all.forEach((r) => routineDays(r).forEach((n) => { m[n] = (m[n] ?? 0) + 1; }));
    return m;
  }, [all]);
  const removeRoutine = async (r: Routine) => {
    const legs = legIdsOf(everyRow, r.id);
    if (!window.confirm(legs.length ? p3.trips.confirmDeleteWithTrips(r.title) : S.confirmDelete(r.title))) return;
    await del.mutateAsync(r.id);
    for (const id of legs) await del.mutateAsync(id); // deleting the main routine soft-deletes its legs (contract §3b)
  };
  // "Planned / average" is shown for the next date that falls on the selected weekday (today counts).
  const dateISO = useMemo(() => nextDateForWeekday(toISODate(new Date()), day), [day]);
  const prayer = usePrayerTimes(dateISO);
  const placeName = useMemo(() => new Map((places.data ?? []).map((p) => [p.id, p.name])), [places.data]);
  const avg = useMemo(
    () => new Map(list.map((r) => [r.id, planVsAverage(r, dateISO, all, events.data ?? [], prayer.data, settings)])),
    [list, dateISO, all, events.data, prayer.data, settings],
  );
  // Copy uses the routine as it is on THIS weekday (overrides merged, per-day pause respected).
  const copySource = useMemo(() => list.map((r) => ({ ...effectiveRoutine(r, day), active: routineAppliesOn(r, day) })), [list, day]);

  const applyOrder = async (next: Routine[]) => {
    await Promise.all(reorderUpdates(next).map((u) => upsert.mutateAsync({ id: u.id, patch: { sort_order: u.sort_order } })));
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
            <Button onClick={() => setEditing({ mode: 'all' })}><Plus size={16} className="me-1 inline" />{S.add}</Button>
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
        <Card><EmptyState title={S.empty} hint={S.emptyHint} /><div className="pb-2 text-center"><Button onClick={() => setEditing({ mode: 'all' })}>{S.add}</Button></div></Card>
      ) : (
        <ul className="space-y-2">
          {list.map((r, i) => {
            const color = r.color ?? BLOCK_KIND_COLORS[r.kind];
            const eff = effectiveRoutine(r, day);
            const days = routineDays(r);
            const hasOverride = dayOverrideOf(r, day) !== null;
            const pausedToday = r.active && !routineAppliesOn(r, day);
            const pva = avg.get(r.id) ?? null;
            const margin = r.kind === 'commute' ? effectiveMarginMin({ marginMin: r.margin_min }, settings) : null;
            return (
              <li
                key={r.id}
                draggable
                onDragStart={() => setDragId(r.id)}
                onDragOver={(e) => { e.preventDefault(); setOverId(r.id); }}
                onDrop={() => dropOn(r.id)}
                onDragEnd={() => { setDragId(null); setOverId(null); }}
                className={`flex items-center gap-2 rounded-xl border bg-surface p-3 shadow-sm ${overId === r.id && dragId !== r.id ? 'border-brand' : 'border-slate-100'} ${dragId === r.id ? 'opacity-50' : ''} ${r.active && !pausedToday ? '' : 'opacity-60'}`}
              >
                <span title={S.drag} className="cursor-grab text-muted"><GripVertical size={18} aria-hidden /></span>
                <span className="h-10 w-1.5 shrink-0 rounded-full" style={{ background: color }} aria-hidden />
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="truncate font-medium">{eff.title}</span>
                    <span className="rounded-full bg-canvas px-2 py-0.5 text-xs text-muted">{BlockKindLabelAr[r.kind]}</span>
                    {days.length > 1 && <span className="rounded-full bg-canvas px-2 py-0.5 text-xs text-muted" title={P.days(days.map((n) => WEEKDAY_AR[n]).join('، '))}>{days.length === 7 ? P.everyDay : days.map((n) => WEEKDAY_AR[n]).join('، ')}</span>}
                    {hasOverride && !pausedToday && <span className="rounded-full bg-brand-light px-2 py-0.5 text-xs">{P.dayOverride}</span>}
                    {pausedToday && <span className="rounded-full bg-amber-50 px-2 py-0.5 text-xs text-amber-800">{P.pausedToday}</span>}
                  </div>
                  <div className="mt-0.5 text-xs text-muted">{S.startLabel}: {describeStart(eff)} · {S.endLabel}: {describeEnd(eff)}</div>
                  {r.kind === 'commute' && (
                    <div className="mt-0.5 text-xs text-muted">
                      {r.from_place_id && r.to_place_id && placeName.has(r.from_place_id) && placeName.has(r.to_place_id) ? `${P.route(placeName.get(r.from_place_id)!, placeName.get(r.to_place_id)!)} · ` : ''}
                      {r.margin_min != null ? P.margin(r.margin_min) : `${P.marginDefault}: ${margin}`}
                    </div>
                  )}
                  {r.kind !== 'commute' && (() => {
                    const legs = legsOf(everyRow, r.id);
                    const items = LEG_SIDES.filter((s) => legs[s]);
                    if (!items.length) return null;
                    return (
                      <ul className="mt-1.5 space-y-0.5 border-s-2 border-slate-100 ps-2" data-testid={`legs-${r.id}`}>
                        {items.map((s) => {
                          const leg = legs[s]!;
                          const o = dayOverrideOf(leg, day);
                          const off = !leg.active || o?.active === false;
                          const dur = o?.duration_min ?? leg.duration_min;
                          const margin = effectiveMarginMin({ marginMin: leg.margin_min }, settings);
                          return (
                            <li key={leg.id} className={`text-xs ${off ? 'text-muted line-through' : 'text-muted'}`}>
                              <span className="font-medium text-ink">{s === 'before' ? TC.to : TC.back}</span> · {leg.title}
                              {dur != null && <> · {TC.minutes(dur)}</>}
                              {margin > 0 && <> · {P.margin(margin)}</>}
                              {off && <> · <span className="no-underline">{TC.pausedToday}</span></>}
                              {!off && o?.duration_min != null && <> · {TC.changedToday}</>}
                            </li>
                          );
                        })}
                      </ul>
                    );
                  })()}
                  {r.learn === false ? (
                    <div className="mt-0.5 flex flex-wrap items-center gap-2 text-xs text-muted">
                      <span>{P.learningOff}</span>
                      <button type="button" className="text-brand underline" onClick={() => upsert.mutate({ id: r.id, patch: { learn: true } })}>{P.resumeLearning}</button>
                    </div>
                  ) : pva && pva.observations > 0 && (
                    <div className="mt-0.5 flex flex-wrap items-center gap-2 text-xs">
                      <span dir="auto">{P.averageLine(formatClock(pva.plannedEnd), formatClock(pva.averageEnd))}</span>
                      <span className="text-muted">{pva.applied ? P.averageNote(pva.observations) : P.notApplied}</span>
                      <button type="button" className="text-brand underline" onClick={() => upsert.mutate({ id: r.id, patch: { learn: false } })}>{P.resetLearning}</button>
                    </div>
                  )}
                </div>
                <label className="flex cursor-pointer items-center" title={S.toggle}>
                  <input type="checkbox" className="h-4 w-4 accent-brand" checked={r.active} aria-label={`${S.toggle}: ${r.title}`}
                    onChange={(e) => upsert.mutate({ id: r.id, patch: { active: e.target.checked } })} />
                </label>
                <div className="flex items-center">
                  <button aria-label={S.moveUp} disabled={i === 0} onClick={() => move(i, i - 1)} className="rounded-lg p-1.5 text-muted hover:bg-slate-100 disabled:opacity-30"><ArrowUp size={16} /></button>
                  <button aria-label={S.moveDown} disabled={i === list.length - 1} onClick={() => move(i, i + 1)} className="rounded-lg p-1.5 text-muted hover:bg-slate-100 disabled:opacity-30"><ArrowDown size={16} /></button>
                  {days.length > 1 && <button aria-label={`${P.editDayOnly}: ${WEEKDAY_AR[day]}`} title={P.editDayOnly} onClick={() => setEditing({ routine: r, mode: 'dayOnly' })} className="rounded-lg p-1.5 text-muted hover:bg-slate-100"><CalendarDays size={16} /></button>}
                  <button aria-label={S.edit} onClick={() => setEditing({ routine: r, mode: 'all' })} className="rounded-lg p-1.5 text-muted hover:bg-slate-100"><Pencil size={16} /></button>
                  <button aria-label={S.delete} onClick={() => void removeRoutine(r)} className="rounded-lg p-1.5 text-red-600 hover:bg-red-50"><Trash2 size={16} /></button>
                </div>
              </li>
            );
          })}
        </ul>
      )}

      {editing && <RoutineForm routine={editing.routine} mode={editing.mode} weekday={day} defaultDay={day} onClose={() => setEditing(null)} />}
      {copying && <CopyDayModal fromDay={day} source={copySource} order={order} onClose={() => setCopying(false)} />}
    </div>
  );
}
