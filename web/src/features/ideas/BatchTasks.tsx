// Member 3 (phase 4, round E) — «أضف عدة مهام»: one line per task, one shared group, one shared moment.
import { useState } from 'react';
import { Button, Input } from '@/shared/ui';
import MomentFields from './MomentFields';
import { useSaveIdea } from './hooks';
import { batchPayloads, batchTitles, emptyDraft, patchOfDraft, type MomentDraft, type MomentError } from './taskMoment';
import { ErrorNote, Modal, Textarea } from './ui';
import { tasksStrings as t } from './strings.tasks';

const ERR: Record<MomentError, string> = { dateRequired: t.errDate, atInvalid: t.errAt, offsetInvalid: t.errOffset };

export default function BatchTasks({ date, onClose }: { date?: string | null; onClose: () => void }) {
  const save = useSaveIdea();
  const [text, setText] = useState('');
  const [group, setGroup] = useState('');
  const [draft, setDraft] = useState<MomentDraft>(() => (date ? { ...emptyDraft(), choice: 'date', date } : emptyDraft()));
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);
  const n = batchTitles(text).length;

  const submit = async () => {
    const r = patchOfDraft(draft);
    if (!r.ok) return setErr(ERR[r.error]);
    const rows = batchPayloads(text, group, r.patch);
    if (rows.length === 0) return setErr(t.batchEmpty);
    setBusy(true);
    try { for (const row of rows) await save.mutateAsync(row); onClose(); }
    catch (e) { setErr(e instanceof Error ? e.message : String(e)); setBusy(false); }
  };
  return (
    <Modal title={t.batchTitle} onClose={onClose}>
      <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); void submit(); }}>
        <Textarea label={t.batchLines} rows={6} value={text} placeholder={t.batchPlaceholder} onChange={(e) => { setText(e.target.value); setErr(''); }} autoFocus />
        <Input label={t.group} value={group} maxLength={80} placeholder={t.groupPlaceholder} onChange={(e) => setGroup(e.target.value)} />
        <MomentFields draft={draft} onChange={(d) => { setDraft(d); setErr(''); }} />
        {n > 0 && <div className="text-xs text-muted" role="status">{t.batchCount(n)}</div>}
        <ErrorNote error={err || null} />
        <div className="flex justify-end gap-2">
          <Button type="button" variant="ghost" onClick={onClose}>{t.cancel}</Button>
          <Button type="submit" disabled={busy || n === 0}>{t.batchAdd}</Button>
        </div>
      </form>
    </Modal>
  );
}
