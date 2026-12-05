// OWNER: Member 2 (half B2) — two small forms over the §4 engine functions:
// 'times'   = «تعديل الأوقات»: the real start/end of a routine occurrence (creates the done occurrence event);
// 'dayOnly' = «تعديل هذا اليوم فقط»: a planned exception with other times on this date.
import { useState, type FormEvent } from 'react';
import { Button, Input } from '@/shared/ui';
import Modal from './Modal';
import { Field } from './formControls';
import { endsNextDay } from './eventDraft';
import { occ } from './strings.occurrence';

const M = occ.modal;

export default function OccurrenceModal({ mode, title, initial, error, busy, onSubmit, onClose }: {
  mode: 'times' | 'dayOnly';
  title: string;
  initial: { start: string; end: string };
  error?: string | null;
  busy?: boolean;
  onSubmit: (start: string, end: string) => void;
  onClose: () => void;
}) {
  const [start, setStart] = useState(initial.start);
  const [end, setEnd] = useState(initial.end);
  const submit = (e: FormEvent) => { e.preventDefault(); onSubmit(start, end); };
  return (
    <Modal title={mode === 'times' ? M.timesTitle : M.dayOnlyTitle} onClose={onClose}>
      <form onSubmit={submit} className="space-y-4" noValidate>
        <p className="text-sm font-medium">{title}</p>
        <p className="text-xs text-muted">{mode === 'times' ? M.timesHint : M.dayOnlyHint}</p>
        <div className="grid grid-cols-2 gap-2">
          <Field label={mode === 'times' ? M.startOptional : M.start}><Input type="time" dir="ltr" value={start} onChange={(e) => setStart(e.target.value)} /></Field>
          <Field label={M.end}><Input type="time" dir="ltr" value={end} onChange={(e) => setEnd(e.target.value)} /></Field>
        </div>
        {mode === 'dayOnly' && endsNextDay({ start, end }) && <p className="-mt-2 text-xs text-muted">{M.nextDay}</p>}
        {error && <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
        <div className="flex justify-end gap-2">
          <Button type="button" variant="ghost" onClick={onClose}>{M.cancel}</Button>
          <Button type="submit" disabled={busy}>{busy ? M.saving : M.save}</Button>
        </div>
      </form>
    </Modal>
  );
}
