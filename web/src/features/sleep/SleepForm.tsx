// Member 3 — manual sleep entry (source: 'manual').
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useState } from 'react';
import type { SleepLog } from '@/shared/types/entities';
import { Button, Input } from '@/shared/ui';
import { ErrorNote, Modal, Select, Textarea, fromLocalInput, toLocalInput } from '../ideas/ui';
import { sleepPayload, useDeleteSleep, useSaveSleep } from './hooks';
import { strings as s } from './strings';

const defaultStart = () => { const d = new Date(); d.setDate(d.getDate() - 1); d.setHours(23, 0, 0, 0); return d.toISOString(); };
const defaultEnd = () => { const d = new Date(); d.setHours(6, 30, 0, 0); return d.toISOString(); };

export default function SleepForm({ log, onClose }: { log?: SleepLog; onClose: () => void }) {
  const save = useSaveSleep();
  const del = useDeleteSleep();
  const opened = useOpenedRev(log);
  const [start, setStart] = useState(toLocalInput(log?.sleep_start ?? defaultStart()));
  const [end, setEnd] = useState(toLocalInput(log?.sleep_end ?? defaultEnd()));
  const [quality, setQuality] = useState(log?.quality != null ? String(log.quality) : '');
  const [notes, setNotes] = useState(log?.notes ?? '');
  const [err, setErr] = useState('');

  const submit = () => {
    const a = fromLocalInput(start), b = fromLocalInput(end);
    if (!a || !b) return setErr(s.invalidTime);
    const mins = (new Date(b).getTime() - new Date(a).getTime()) / 60000;
    if (mins <= 0) return setErr(s.endBeforeStart);
    if (mins > 24 * 60) return setErr(s.tooLong);
    save.mutate({ ...opened, ...(log ? sleepPayload(log) : {}), sleep_start: a, sleep_end: b, source: log?.source ?? 'manual', quality: quality ? Number(quality) : null, notes: notes.trim() || null },
      { onSuccess: onClose, onError: (e) => setErr(e instanceof Error ? e.message : String(e)) });
  };

  return (
    <Modal title={log ? s.formEdit : s.formNew} onClose={onClose}>
      <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); submit(); }}>
        <Input label={s.fStart} type="datetime-local" value={start} onChange={(e) => setStart(e.target.value)} />
        <Input label={s.fEnd} type="datetime-local" value={end} onChange={(e) => setEnd(e.target.value)} />
        <Select label={s.fQuality} value={quality} onChange={(e) => setQuality(e.target.value)}>
          <option value="">{s.unset}</option>{[1, 2, 3, 4, 5].map((n) => <option key={n} value={n}>{n}</option>)}
        </Select>
        <Textarea label={s.fNotes} rows={2} value={notes} onChange={(e) => setNotes(e.target.value)} />
        <ErrorNote error={err || null} />
        <div className="flex items-center gap-2">
          <Button type="submit" className="min-h-11" disabled={save.isPending}>{s.save}</Button>
          <Button type="button" variant="ghost" className="min-h-11" onClick={onClose}>{s.cancel}</Button>
          {log && <Button type="button" variant="danger" className="ms-auto min-h-11" onClick={() => { if (window.confirm(s.confirmDelete)) del.mutate(log.id, { onSuccess: onClose }); }}>{s.delete}</Button>}
        </div>
      </form>
    </Modal>
  );
}
