// Member 3 (round M) — add / edit a routine list, with its steps and delete.
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useState } from 'react';
import { ChevronDown, ChevronUp, X } from 'lucide-react';
import { useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { toISODate } from '@/shared/lib/time';
import type { StepList } from '@/shared/types/entities';
import { Button, Input } from '@/shared/ui';
import { ErrorNote, Modal } from '../ideas/ui';
import { draftOf, fieldsOf, moveStep, newListRow, newStep, type ListDraft, type StepDraft } from './stepForm';
import { strings } from './strings';

const s = strings.routine;
const iconCls = 'flex h-11 w-11 shrink-0 items-center justify-center rounded-xl text-muted disabled:opacity-30';

export default function StepListForm({ list, lists, onClose, onDeleted }: {
  list?: StepList; lists: readonly StepList[]; onClose: () => void; onDeleted?: () => void;
}) {
  const save = useUpsertRow('step_lists');
  const del = useSoftDelete('step_lists');
  const opened = useOpenedRev(list);
  const [d, setDraft] = useState<ListDraft>(() => draftOf(list));
  const [err, setErr] = useState('');
  const set = (patch: Partial<ListDraft>) => setDraft((old) => ({ ...old, ...patch }));
  const setStep = (i: number, patch: Partial<StepDraft>) => set({ steps: d.steps.map((x, j) => (j === i ? { ...x, ...patch } : x)) });
  const busy = save.isPending || del.isPending;

  const submit = () => {
    const result = fieldsOf(d);
    if ('error' in result) return setErr(result.error);
    setErr('');
    const row = list ? { ...list, ...result.fields } : newListRow(result.fields, lists, toISODate(new Date()));
    save.mutate({ ...row, ...opened }, { onSuccess: onClose });
  };
  const remove = () => {
    if (list && window.confirm(s.confirmDelete)) del.mutate(list.id, { onSuccess: () => { onClose(); onDeleted?.(); } });
  };

  return (
    <Modal title={list ? s.formEdit : s.formNew} onClose={onClose}>
      <form className="space-y-4" noValidate onSubmit={(e) => { e.preventDefault(); submit(); }}>
        <Input label={s.fTitle} value={d.title} onChange={(e) => set({ title: e.target.value })} autoFocus={!list} />
        <Input label={s.fStart} type="time" value={d.start} onChange={(e) => set({ start: e.target.value })} />

        <fieldset>
          <legend className="mb-2 text-[15px] font-bold">{s.fDays}</legend>
          <div className="flex gap-1">
            {[6, 7, 1, 2, 3, 4, 5].map((dow) => {
              const on = (d.daysMask & (1 << (dow - 1))) !== 0;
              return (
                <button key={dow} type="button" aria-label={strings.dayName[dow]} aria-pressed={on} onClick={() => set({ daysMask: d.daysMask ^ (1 << (dow - 1)) })}
                  className={`min-h-11 flex-1 rounded-xl text-sm ${on ? 'border-2 border-brand bg-brand-light font-semibold' : 'border border-line bg-surface'}`}>
                  {strings.dayLetter[dow]}
                </button>
              );
            })}
          </div>
        </fieldset>

        <fieldset className="space-y-3">
          <legend className="mb-2 text-[15px] font-bold">{s.steps}</legend>
          {d.steps.map((step, i) => (
            <div key={step.id} className="space-y-1 rounded-xl bg-fill p-2">
              <div className="flex gap-2">
                <div className="min-w-0 flex-1">
                  <Input aria-label={s.stepTitle(i + 1)} placeholder={s.stepTitle(i + 1)} value={step.title} onChange={(e) => setStep(i, { title: e.target.value })} />
                </div>
                <div className="w-20 shrink-0">
                  <Input aria-label={s.stepMinutes(i + 1)} type="number" min={1} max={240} inputMode="numeric" value={step.minutes} onChange={(e) => setStep(i, { minutes: e.target.value })} />
                </div>
              </div>
              <div className="flex justify-end">
                <button type="button" aria-label={s.moveUp(i + 1)} className={iconCls} disabled={i === 0} onClick={() => set({ steps: moveStep(d.steps, i, -1) })}><ChevronUp size={18} /></button>
                <button type="button" aria-label={s.moveDown(i + 1)} className={iconCls} disabled={i === d.steps.length - 1} onClick={() => set({ steps: moveStep(d.steps, i, 1) })}><ChevronDown size={18} /></button>
                <button type="button" aria-label={s.removeStep(i + 1)} className={iconCls} onClick={() => set({ steps: d.steps.filter((_, j) => j !== i) })}><X size={18} /></button>
              </div>
            </div>
          ))}
          <Button type="button" variant="ghost" className="min-h-11 w-full" onClick={() => set({ steps: [...d.steps, newStep()] })}>{s.addStep}</Button>
        </fieldset>

        <ErrorNote error={err || save.error || del.error} />
        <Button type="submit" className="min-h-11 w-full" disabled={busy}>{list ? strings.save : s.create}</Button>
        <div className="flex justify-between">
          {list
            ? <button type="button" className="min-h-11 px-3 text-sm text-red-700" disabled={busy} onClick={remove}>{s.delete}</button>
            : <span />}
          <Button type="button" variant="ghost" className="min-h-11" onClick={onClose}>{strings.cancel}</Button>
        </div>
      </form>
    </Modal>
  );
}
