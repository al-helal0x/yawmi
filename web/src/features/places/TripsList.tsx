// Member 3 — trips list: actual duration, per-route averages, manual add.
import { useMemo, useState } from 'react';
import { addMinutes } from '@/shared/lib/time';
import type { Trip } from '@/shared/types/entities';
import { Button, Card, EmptyState, Input, Spinner } from '@/shared/ui';
import { ErrorNote, Modal, Select, Textarea, fmtDate, fmtMinutes, fmtTime, fromLocalInput, toLocalInput } from '../ideas/ui';
import { useDeleteTrip, usePlaces, useSaveTrip, useTrips } from './hooks';
import { prefillDuration, routeStats, tripMinutes } from './tripStats';
import { useRows } from '@/shared/lib/useTable';
import { strings as s } from './strings';

export default function TripsList() {
  const { data: trips = [], isLoading, error } = useTrips();
  const { data: places = [] } = usePlaces();
  const del = useDeleteTrip();
  const [adding, setAdding] = useState(false);
  const name = (id: string | null) => places.find((p) => p.id === id)?.name ?? s.unknownPlace;
  const live = useMemo(() => trips.filter((t) => !t.deleted_at).sort((a, b) => b.started_at.localeCompare(a.started_at)), [trips]);
  const routes = useMemo(() => routeStats(live), [live]);

  return (
    <div className="space-y-4">
      <div className="flex justify-end"><Button onClick={() => setAdding(true)}>{s.tripAdd}</Button></div>
      <ErrorNote error={error ?? del.error} />
      {isLoading ? <Spinner /> : live.length === 0 ? <EmptyState title={s.tripsEmpty} hint={s.tripsEmptyHint} /> : (
        <>
          {routes.length > 0 && (
            <section className="space-y-2">
              <h3 className="font-medium">{s.routeAverages}</h3>
              <ul className="grid gap-2 sm:grid-cols-2">
                {routes.map((r) => (
                  <li key={`${r.fromId}>${r.toId}`}>
                    <Card className="!p-3"><div className="text-sm font-medium">{name(r.fromId)} ← {name(r.toId)}</div>
                      <div className="text-xs text-muted">{fmtMinutes(r.avgMin)} · {s.routeCount(r.count)}</div></Card>
                  </li>
                ))}
              </ul>
            </section>
          )}
          <section className="space-y-2">
            <h3 className="font-medium">{s.recentTrips}</h3>
            <ul className="space-y-2">
              {live.map((t) => {
                const m = tripMinutes(t);
                return (
                  <li key={t.id}>
                    <Card className="flex items-center justify-between gap-2 !p-3">
                      <div className="min-w-0">
                        <div className="truncate font-medium">{name(t.from_place_id)} ← {name(t.to_place_id)}</div>
                        <div className="text-xs text-muted">{fmtDate(t.started_at)} · {fmtTime(t.started_at)} · {t.source === 'auto' ? s.sourceAuto : s.sourceManual}</div>
                        {t.notes && <div className="mt-0.5 text-xs text-muted">{t.notes}</div>}
                      </div>
                      <div className="flex shrink-0 items-center gap-2">
                        <span className="rounded-full bg-brand-light px-2 py-0.5 text-sm text-brand-dark" title={s.actualDuration}>{m == null ? s.inProgress : fmtMinutes(m)}</span>
                        <Button variant="ghost" onClick={() => { if (window.confirm(s.confirmDeleteTrip)) del.mutate(t.id); }}>{s.deleteTrip}</Button>
                      </div>
                    </Card>
                  </li>
                );
              })}
            </ul>
          </section>
        </>
      )}
      {adding && <TripForm onClose={() => setAdding(false)} />}
    </div>
  );
}

function TripForm({ onClose }: { onClose: () => void }) {
  const save = useSaveTrip();
  const { data: places = [] } = usePlaces();
  const list = places.filter((p) => !p.deleted_at);
  const [from, setFrom] = useState('');
  const [to, setTo] = useState('');
  const [started, setStarted] = useState(toLocalInput(new Date().toISOString()));
  const { data: routines = [] } = useRows('routines');
  const { data: allTrips = [] } = useTrips();
  const [duration, setDuration] = useState('30');
  const [durTouched, setDurTouched] = useState(false);   // the user typed a value: never overwrite it
  const auto = useMemo(() => prefillDuration(from || null, to || null, routines, allTrips), [from, to, routines, allTrips]);
  const autoShown = !durTouched && auto != null;
  const shownDuration = autoShown ? String(auto) : duration;
  const [notes, setNotes] = useState('');
  const [err, setErr] = useState('');

  const submit = () => {
    const iso = fromLocalInput(started);
    const d = Number(shownDuration);
    if (!iso) return setErr(s.tripDateInvalid);
    if (!Number.isInteger(d) || d <= 0) return setErr(s.tripDurationInvalid);
    const row: Partial<Trip> & Record<string, unknown> = {
      from_place_id: from || null, to_place_id: to || null, started_at: iso, ended_at: addMinutes(new Date(iso), d).toISOString(),
      duration_min: d, distance_m: null, source: 'manual', notes: notes.trim() || null,
    };
    save.mutate(row, { onSuccess: onClose, onError: (e) => setErr(e instanceof Error ? e.message : String(e)) });
  };

  return (
    <Modal title={s.tripNew} onClose={onClose}>
      <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); submit(); }}>
        <div className="grid grid-cols-2 gap-3">
          <Select label={s.tripFrom} value={from} onChange={(e) => setFrom(e.target.value)}>
            <option value="">{s.tripNoPlace}</option>{list.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
          </Select>
          <Select label={s.tripTo} value={to} onChange={(e) => setTo(e.target.value)}>
            <option value="">{s.tripNoPlace}</option>{list.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
          </Select>
          <Input label={s.tripStarted} type="datetime-local" value={started} onChange={(e) => setStarted(e.target.value)} />
          <Input label={s.tripDuration} type="number" min={1} value={shownDuration} onChange={(e) => { setDurTouched(true); setDuration(e.target.value); }} />
          {autoShown && <p className="col-span-2 -mt-1 text-xs text-muted" data-testid="trip-prefill-hint">{s.tripDurationAuto(auto as number)}</p>}
        </div>
        <Textarea label={s.tripNotes} rows={2} value={notes} onChange={(e) => setNotes(e.target.value)} />
        <ErrorNote error={err || null} />
        <div className="flex justify-end gap-2">
          <Button type="button" variant="ghost" onClick={onClose}>{s.cancel}</Button>
          <Button type="submit" disabled={save.isPending}>{s.save}</Button>
        </div>
      </form>
    </Modal>
  );
}
