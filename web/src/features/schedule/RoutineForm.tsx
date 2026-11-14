// OWNER: Member 2 — create / edit a routine template (all `routines` fields).
import { useMemo, useState, type FormEvent } from 'react';
import { Button, Input } from '@/shared/ui';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import type { Routine } from '@/shared/types/entities';
import { BlockKindLabelAr, BlockKindValues, PrayerNameLabelAr, PrayerNameValues } from '@/shared/types/enums';
import { BLOCK_KIND_COLORS } from '@/shared/types/enums';
import Modal from './Modal';
import { Field, Select, Toggle } from './formControls';
import { WEEKDAY_AR } from './format';
import { draftFromRoutine, draftToPayload, emptyDraft, nextSortOrder, validateDraft, type RoutineDraft } from './routineDraft';
import { strings } from './strings';

const S = strings.routineForm;
const PALETTE = ['#2563eb', '#7c3aed', '#0f766e', '#16a34a', '#f59e0b', '#ea580c', '#dc2626', '#db2777', '#64748b'];

function PrayerOffset({ prefix, d, set, err }: { prefix: 'start' | 'end'; d: RoutineDraft; set: (p: Partial<RoutineDraft>) => void; err?: string }) {
  const k = (s: string) => `${prefix}_${s}` as keyof RoutineDraft;
  return (
    <div className="grid grid-cols-3 gap-2">
      <Field label={S.prayer}>
        <Select value={d[k('prayer')] as string} onChange={(e) => set({ [k('prayer')]: e.target.value } as Partial<RoutineDraft>)}>
          {PrayerNameValues.map((p) => <option key={p} value={p}>{PrayerNameLabelAr[p]}</option>)}
        </Select>
      </Field>
      <Field label={S.offsetDir}>
        <Select value={d[k('dir')] as string} onChange={(e) => set({ [k('dir')]: e.target.value } as Partial<RoutineDraft>)}>
          <option value="after">{S.after}</option>
          <option value="before">{S.before}</option>
        </Select>
      </Field>
      <Field label={S.offsetMin} error={err}>
        <Input type="number" inputMode="numeric" min={0} max={600} dir="ltr" value={d[k('offset')] as string} onChange={(e) => set({ [k('offset')]: e.target.value } as Partial<RoutineDraft>)} />
      </Field>
    </div>
  );
}

export default function RoutineForm({ routine, defaultDay, onClose }: { routine?: Routine; defaultDay: number; onClose: () => void }) {
  const [d, setD] = useState<RoutineDraft>(() => (routine ? draftFromRoutine(routine) : emptyDraft(defaultDay)));
  const [errors, setErrors] = useState<ReturnType<typeof validateDraft>>({});
  const [failed, setFailed] = useState(false);
  const routines = useRows('routines');
  const places = useRows('places');
  const goals = useRows('goals');
  const upsert = useUpsertRow('routines');
  const set = (p: Partial<RoutineDraft>) => setD((x) => ({ ...x, ...p }));

  const all = routines.data ?? [];
  const hasPrevious = useMemo(() => {
    const day = all.filter((r) => r.day_of_week === d.day_of_week && r.id !== routine?.id && r.active);
    if (!routine || routine.day_of_week !== d.day_of_week) return day.length > 0; // new / moved → goes last
    return day.some((r) => r.sort_order < routine.sort_order);
  }, [all, d.day_of_week, routine]);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    const errs = validateDraft(d);
    setErrors(errs);
    setFailed(false);
    if (Object.keys(errs).length) return;
    const sort = routine && routine.day_of_week === d.day_of_week ? routine.sort_order : nextSortOrder(all, d.day_of_week);
    try {
      await upsert.mutateAsync({ ...(routine ? { id: routine.id } : {}), ...draftToPayload(d, sort) });
      onClose();
    } catch { setFailed(true); }
  };

  return (
    <Modal title={routine ? S.editTitle : S.addTitle} onClose={onClose}>
      <form onSubmit={submit} className="space-y-4" noValidate>
        <Input label={S.title} placeholder={S.titlePlaceholder} value={d.title} onChange={(e) => set({ title: e.target.value })} autoFocus />
        {errors.title && <p role="alert" className="-mt-3 text-xs text-red-600">{errors.title}</p>}

        <div className="grid grid-cols-2 gap-2">
          <Field label={S.kind}>
            <Select value={d.kind} onChange={(e) => set({ kind: e.target.value as RoutineDraft['kind'] })}>
              {BlockKindValues.map((k) => <option key={k} value={k}>{BlockKindLabelAr[k]}</option>)}
            </Select>
          </Field>
          <Field label={S.day}>
            <Select value={d.day_of_week} onChange={(e) => set({ day_of_week: Number(e.target.value) })}>
              {[6, 7, 1, 2, 3, 4, 5].map((n) => <option key={n} value={n}>{WEEKDAY_AR[n]}</option>)}
            </Select>
          </Field>
        </div>

        <fieldset className="space-y-2 rounded-xl border border-slate-100 p-3">
          <legend className="px-1 text-sm font-medium">{S.startMode}</legend>
          <Select aria-label={S.startMode} value={d.start_mode} onChange={(e) => set({ start_mode: e.target.value as RoutineDraft['start_mode'] })}>
            <option value="fixed">{S.startFixed}</option>
            <option value="prayer_relative">{S.startPrayer}</option>
            <option value="after_previous">{S.startAfterPrev}</option>
          </Select>
          {d.start_mode === 'fixed' && (
            <Field label={S.time} error={errors.start_time}>
              <Input type="time" dir="ltr" value={d.start_time} onChange={(e) => set({ start_time: e.target.value })} />
            </Field>
          )}
          {d.start_mode === 'prayer_relative' && <PrayerOffset prefix="start" d={d} set={set} err={errors.start_offset} />}
          {d.start_mode === 'after_previous' && !hasPrevious && <p role="status" className="rounded-lg bg-amber-50 px-3 py-2 text-xs text-amber-800">{S.warnNoPrevious}</p>}
        </fieldset>

        <fieldset className="space-y-2 rounded-xl border border-slate-100 p-3">
          <legend className="px-1 text-sm font-medium">{S.endMode}</legend>
          <Select aria-label={S.endMode} value={d.end_mode} onChange={(e) => set({ end_mode: e.target.value as RoutineDraft['end_mode'] })}>
            <option value="duration">{S.endDuration}</option>
            <option value="fixed">{S.endFixed}</option>
            <option value="prayer_relative">{S.endPrayer}</option>
          </Select>
          {d.end_mode === 'duration' && (
            <Field label={S.duration} error={errors.duration_min}>
              <Input type="number" inputMode="numeric" min={1} dir="ltr" value={d.duration_min} onChange={(e) => set({ duration_min: e.target.value })} />
            </Field>
          )}
          {d.end_mode === 'fixed' && (
            <Field label={S.time} error={errors.end_time} hint={S.midnightHint}>
              <Input type="time" dir="ltr" value={d.end_time} onChange={(e) => set({ end_time: e.target.value })} />
            </Field>
          )}
          {d.end_mode === 'prayer_relative' && <PrayerOffset prefix="end" d={d} set={set} err={errors.end_offset} />}
        </fieldset>

        <div className="grid grid-cols-2 gap-2">
          <Field label={S.place}>
            <Select value={d.place_id} onChange={(e) => set({ place_id: e.target.value })}>
              <option value="">{S.noPlace}</option>
              {(places.data ?? []).map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
            </Select>
          </Field>
          <Field label={S.companionGoal}>
            <Select value={d.companion_goal_id} onChange={(e) => set({ companion_goal_id: e.target.value })}>
              <option value="">{S.noGoal}</option>
              {(goals.data ?? []).filter((g) => g.active).map((g) => <option key={g.id} value={g.id}>{g.title}</option>)}
            </Select>
          </Field>
        </div>

        <div>
          <span className="mb-1 block text-sm text-muted">{S.color}</span>
          <div className="flex flex-wrap items-center gap-2">
            <button type="button" onClick={() => set({ color: '' })} aria-pressed={d.color === ''}
              className={`rounded-full border px-3 py-1 text-xs ${d.color === '' ? 'border-brand bg-brand-light' : 'border-slate-200'}`}>
              <span className="me-1 inline-block h-2.5 w-2.5 rounded-full align-middle" style={{ background: BLOCK_KIND_COLORS[d.kind] }} />{S.defaultColor}
            </button>
            {PALETTE.map((c) => (
              <button key={c} type="button" aria-label={c} aria-pressed={d.color === c} onClick={() => set({ color: c })}
                className={`h-7 w-7 rounded-full border-2 ${d.color === c ? 'border-ink' : 'border-transparent'}`} style={{ background: c }} />
            ))}
          </div>
        </div>

        <Toggle checked={d.active} onChange={(v) => set({ active: v })} label={S.active} />

        {failed && <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{S.saveFailed}</p>}
        <div className="flex justify-end gap-2 pt-1">
          <Button type="button" variant="ghost" onClick={onClose}>{S.cancel}</Button>
          <Button type="submit" disabled={upsert.isPending}>{upsert.isPending ? S.saving : S.save}</Button>
        </div>
      </form>
    </Modal>
  );
}
