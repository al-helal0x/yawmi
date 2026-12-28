// OWNER: Member 2 — one-off event for a specific day, or an exception that replaces a routine block.
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useState, type FormEvent } from 'react';
import { Button, Input } from '@/shared/ui';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import type { CalEvent } from '@/shared/types/entities';
import type { ResolvedBlock } from '@/shared/types/engine';
import { BlockKindLabelAr, BlockKindValues, EventStatusLabelAr, EventStatusValues, PrayerNameLabelAr, PrayerNameValues } from '@/shared/types/enums';
import { isoDow, hhmmOn } from '@/shared/lib/time';
import Modal from './Modal';
import { Field, Select, TextArea, Toggle } from './formControls';
import { anchorPreview, draftFromBlock, draftFromEvent, durationFromTimes, emptyEventDraft, endsNextDay, eventDraftToPayload, validateEventDraft, type EventDraft } from './eventDraft';
import { usePrayerTimes } from '@/features/prayer/usePrayerTimes';
import { isValidISODate } from './dates';
import { formatClock } from './format';
import { routineDays } from './engine/phase3';
import { strings } from './strings';
import { occ } from './strings.occurrence';

const S = strings.eventForm;

interface Props {
  dateISO: string;
  /** Edit this event. */
  event?: CalEvent;
  /** Create an exception for this routine block. */
  fromBlock?: ResolvedBlock;
  onClose: () => void;
}

export default function EventForm({ dateISO, event, fromBlock, onClose }: Props) {
  const opened = useOpenedRev(event);
  const [d, setD] = useState<EventDraft>(() => (event ? draftFromEvent(event) : fromBlock ? draftFromBlock(fromBlock) : emptyEventDraft(dateISO)));
  const [errors, setErrors] = useState<ReturnType<typeof validateEventDraft>>({});
  const [failed, setFailed] = useState(false);
  const places = useRows('places');
  const routines = useRows('routines');
  const upsert = useUpsertRow('events');
  const del = useSoftDelete('events');
  const set = (p: Partial<EventDraft>) => setD((x) => ({ ...x, ...p }));

  // Prayer times of the chosen date drive the anchored preview (and are what gets stored).
  const prayerQ = usePrayerTimes(isValidISODate(d.date) ? d.date : dateISO);
  const prayer = prayerQ.data;
  const preview = anchorPreview(d, prayer);
  const toggleAnchor = (on: boolean) =>
    set(on ? { anchored: true, duration_min: durationFromTimes(d) }
      : { anchored: false, ...(preview ? { start: formatClock(preview.start), end: formatClock(preview.end) } : {}) });

  const dow = /^\d{4}-\d{2}-\d{2}$/.test(d.date) ? isoDow(hhmmOn(d.date, '12:00')) : null;
  const dayRoutines = (routines.data ?? []).filter((r) => !dow || routineDays(r).includes(dow));
  const title = event ? S.editTitle : fromBlock ? S.exceptionTitle : S.addTitle;

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    const errs = validateEventDraft(d, { prayerAvailable: !!prayer });
    setErrors(errs);
    setFailed(false);
    if (Object.keys(errs).length) return;
    try {
      await upsert.mutateAsync({ ...opened, ...(event ? { id: event.id } : {}), ...eventDraftToPayload(d, prayer) });
      onClose();
    } catch { setFailed(true); }
  };

  const remove = async () => {
    if (!event || !window.confirm(S.confirmDelete(event.title))) return;
    try { await del.mutateAsync(event.id); onClose(); } catch { setFailed(true); }
  };

  return (
    <Modal title={title} onClose={onClose}>
      <form onSubmit={submit} className="space-y-4" noValidate>
        <Input label={S.title} value={d.title} onChange={(e) => set({ title: e.target.value })} autoFocus />
        {errors.title && <p role="alert" className="-mt-3 text-xs text-red-600">{errors.title}</p>}

        <div className="grid grid-cols-2 gap-2">
          <Field label={S.kind}>
            <Select value={d.kind} onChange={(e) => set({ kind: e.target.value as EventDraft['kind'] })}>
              {BlockKindValues.map((k) => <option key={k} value={k}>{BlockKindLabelAr[k]}</option>)}
            </Select>
          </Field>
          <Field label={S.status}>
            <Select value={d.status} onChange={(e) => set({ status: e.target.value as EventDraft['status'] })}>
              {EventStatusValues.map((s) => <option key={s} value={s}>{EventStatusLabelAr[s]}</option>)}
            </Select>
          </Field>
        </div>

        <Field label={S.date} error={errors.date}>
          <Input type="date" dir="ltr" value={d.date} onChange={(e) => set({ date: e.target.value })} />
        </Field>
        <div className="space-y-2 rounded-xl border border-slate-100 p-3">
          <Toggle checked={d.anchored} onChange={toggleAnchor} label={S.anchor} />
          {d.anchored && (
            <>
              <p className="text-xs text-muted">{S.anchorHint}</p>
              <div className="grid grid-cols-3 gap-2">
                <Field label={S.anchorPrayer}>
                  <Select value={d.anchor_prayer} onChange={(e) => set({ anchor_prayer: e.target.value as EventDraft['anchor_prayer'] })}>
                    {PrayerNameValues.map((p) => <option key={p} value={p}>{PrayerNameLabelAr[p]}</option>)}
                  </Select>
                </Field>
                <Field label={S.anchorDir}>
                  <Select value={d.anchor_dir} onChange={(e) => set({ anchor_dir: e.target.value as EventDraft['anchor_dir'] })}>
                    <option value="before">{S.anchorBefore}</option>
                    <option value="after">{S.anchorAfter}</option>
                  </Select>
                </Field>
                <Field label={S.anchorOffset} error={errors.anchor}>
                  <Input type="number" inputMode="numeric" min={0} max={720} dir="ltr" value={d.anchor_offset} onChange={(e) => set({ anchor_offset: e.target.value })} />
                </Field>
              </div>
              {prayerQ.isLoading && <p className="text-xs text-muted">{S.anchorLoading}</p>}
              {prayer && (
                <>
                  <Field label={S.anchorDuration} error={errors.duration}>
                    <Input type="number" inputMode="numeric" min={1} dir="ltr" value={d.duration_min} onChange={(e) => set({ duration_min: e.target.value })} />
                  </Field>
                  {preview && (
                    <p role="status" className="rounded-lg bg-brand-light px-3 py-2 text-sm text-brand-dark">
                      {S.anchorResult(formatClock(preview.start), formatClock(preview.end))}
                    </p>
                  )}
                </>
              )}
              {!prayerQ.isLoading && !prayer && <p role="status" className="rounded-lg bg-amber-50 px-3 py-2 text-xs text-amber-800">{S.anchorUnavailable}</p>}
            </>
          )}
        </div>

        {(!d.anchored || (!prayerQ.isLoading && !prayer)) && (
          <>
            <div className="grid grid-cols-2 gap-2">
              <Field label={S.start}><Input type="time" dir="ltr" value={d.start} onChange={(e) => set({ start: e.target.value })} /></Field>
              <Field label={S.end}><Input type="time" dir="ltr" value={d.end} onChange={(e) => set({ end: e.target.value })} /></Field>
            </div>
            {errors.times && <p role="alert" className="-mt-3 text-xs text-red-600">{errors.times}</p>}
            {endsNextDay(d) && <p className="-mt-3 text-xs text-muted">{S.nextDayHint}</p>}
          </>
        )}

        {d.kind === 'commute' && (
          <div className="space-y-1">
            <div className="grid grid-cols-2 gap-2">
              <Field label={occ.trip.from}>
                <Select value={d.from_place_id} onChange={(e) => set({ from_place_id: e.target.value })}>
                  <option value="">{occ.trip.noPlace}</option>
                  {(places.data ?? []).map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
                </Select>
              </Field>
              <Field label={occ.trip.to}>
                <Select value={d.to_place_id} onChange={(e) => set({ to_place_id: e.target.value })}>
                  <option value="">{occ.trip.noPlace}</option>
                  {(places.data ?? []).map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
                </Select>
              </Field>
            </div>
            {errors.route && <p role="alert" className="text-xs text-red-600">{errors.route}</p>}
          </div>
        )}

        <Field label={S.place}>
          <Select value={d.place_id} onChange={(e) => set({ place_id: e.target.value })}>
            <option value="">{S.noPlace}</option>
            {(places.data ?? []).map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
          </Select>
        </Field>

        <div className="space-y-2 rounded-xl border border-slate-100 p-3">
          <Toggle checked={d.is_exception} onChange={(v) => set({ is_exception: v, routine_id: v ? d.routine_id : '' })} label={S.exception} />
          {d.is_exception && (
            <Field label={S.routine} error={errors.routine}>
              <Select value={d.routine_id} onChange={(e) => set({ routine_id: e.target.value })}>
                <option value="">{S.noRoutine}</option>
                {dayRoutines.map((r) => <option key={r.id} value={r.id}>{r.title}</option>)}
                {d.routine_id && !dayRoutines.some((r) => r.id === d.routine_id) && <option value={d.routine_id}>{d.title}</option>}
              </Select>
            </Field>
          )}
        </div>

        <Field label={S.notes}><TextArea value={d.notes} onChange={(e) => set({ notes: e.target.value })} /></Field>

        {failed && <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{S.saveFailed}</p>}
        <div className="flex items-center justify-between gap-2 pt-1">
          <div>{event && <Button type="button" variant="danger" onClick={remove} disabled={del.isPending}>{S.delete}</Button>}</div>
          <div className="flex gap-2">
            <Button type="button" variant="ghost" onClick={onClose}>{S.cancel}</Button>
            <Button type="submit" disabled={upsert.isPending}>{upsert.isPending ? S.saving : S.save}</Button>
          </div>
        </div>
      </form>
    </Modal>
  );
}
