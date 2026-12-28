// Member 3 (phase 4, round E) — task details: moment, lead times, group.
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useState } from 'react';
import type { Idea } from '@/shared/types/entities';
import { Button, Input } from '@/shared/ui';
import MomentFields from './MomentFields';
import { ideaPayload, useSaveIdea } from './hooks';
import { normalizeGroup } from './reminders';
import { draftOf, patchOfDraft, type MomentDraft, type MomentError } from './taskMoment';
import { ErrorNote, Modal } from './ui';
import { tasksStrings as t } from './strings.tasks';

const ERR: Record<MomentError, string> = { dateRequired: t.errDate, atInvalid: t.errAt, offsetInvalid: t.errOffset };

export default function TaskForm({ task, onClose }: { task: Idea; onClose: () => void }) {
  const save = useSaveIdea();
  const opened = useOpenedRev(task);
  const [draft, setDraft] = useState<MomentDraft>(draftOf(task));
  const [group, setGroup] = useState(task.group_name ?? '');
  const [err, setErr] = useState('');

  const submit = () => {
    const r = patchOfDraft(draft);
    if (!r.ok) return setErr(ERR[r.error]);
    save.mutate({ ...opened, ...ideaPayload(task), ...r.patch, group_name: normalizeGroup(group) }, { onSuccess: onClose, onError: (e) => setErr(e instanceof Error ? e.message : String(e)) });
  };
  return (
    <Modal title={t.formTitle} onClose={onClose}>
      <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); submit(); }}>
        <div className="font-medium">{task.title}</div>
        <MomentFields draft={draft} onChange={(d) => { setDraft(d); setErr(''); }} />
        <Input label={t.group} value={group} maxLength={80} placeholder={t.groupPlaceholder} onChange={(e) => setGroup(e.target.value)} />
        <ErrorNote error={err || null} />
        <div className="flex justify-end gap-2">
          <Button type="button" variant="ghost" onClick={onClose}>{t.cancel}</Button>
          <Button type="submit" disabled={save.isPending}>{t.save}</Button>
        </div>
      </form>
    </Modal>
  );
}
