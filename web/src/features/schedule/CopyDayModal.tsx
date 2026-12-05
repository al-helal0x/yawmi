// OWNER: Member 2 — copy one weekday's routines onto other weekdays.
import { useState } from 'react';
import { Button } from '@/shared/ui';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import type { Routine } from '@/shared/types/entities';
import Modal from './Modal';
import { Toggle } from './formControls';
import { WEEKDAY_AR } from './format';
import { copyPayloads, nextSortOrder } from './routineDraft';
import { routineDays, setRoutineDays } from './engine/phase3';
import { strings } from './strings';

const S = strings.copy;

export default function CopyDayModal({ fromDay, source, order, onClose }: { fromDay: number; source: Routine[]; order: number[]; onClose: () => void }) {
  const [targets, setTargets] = useState<number[]>([]);
  const [replace, setReplace] = useState(false);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState<string | null>(null);
  const all = useRows('routines');
  const upsert = useUpsertRow('routines');
  const del = useSoftDelete('routines');

  const toggle = (n: number) => setTargets((t) => (t.includes(n) ? t.filter((x) => x !== n) : [...t, n]));

  const run = async () => {
    if (!targets.length) return setMsg(S.pick);
    if (!source.length) return setMsg(S.nothing);
    setBusy(true); setMsg(null);
    try {
      const rows = all.data ?? [];
      for (const day of targets) {
        if (replace) {
          // Phase 3: a routine that also runs on other weekdays only loses THIS weekday; deleting it would wipe the other days too.
          await Promise.all(rows.filter((r) => routineDays(r).includes(day)).map((r) => {
            const rest = routineDays(r).filter((n) => n !== day);
            const change = rest.length ? setRoutineDays(r, rest) : null;
            return change ? upsert.mutateAsync({ id: r.id, ...change }) : del.mutateAsync(r.id);
          }));
        }
        const first = replace ? 1 : nextSortOrder(rows, day);
        for (const p of copyPayloads(source, day, first)) await upsert.mutateAsync(p); // sequential keeps sort_order stable
      }
      onClose();
    } catch {
      setMsg(S.failed);
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal title={S.title} onClose={onClose}>
      <div className="space-y-4">
        <p className="text-sm text-muted">{S.from(WEEKDAY_AR[fromDay])} · {strings.routines.count(source.length)}</p>
        <div>
          <div className="mb-2 text-sm font-medium">{S.targets}</div>
          <div className="grid grid-cols-2 gap-2 sm:grid-cols-3">
            {order.filter((n) => n !== fromDay).map((n) => (
              <label key={n} className={`flex cursor-pointer items-center gap-2 rounded-xl border px-3 py-2 text-sm ${targets.includes(n) ? 'border-brand bg-brand-light' : 'border-slate-200'}`}>
                <input type="checkbox" className="accent-brand" checked={targets.includes(n)} onChange={() => toggle(n)} />
                {WEEKDAY_AR[n]}
              </label>
            ))}
          </div>
        </div>
        <div className="space-y-1">
          <Toggle checked={replace} onChange={setReplace} label={replace ? S.modeReplace : S.modeAppend} />
          {replace && <p className="text-xs text-red-600">{S.replaceWarn}</p>}
        </div>
        {msg && <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{msg}</p>}
        <div className="flex justify-end gap-2">
          <Button variant="ghost" onClick={onClose}>{strings.routineForm.cancel}</Button>
          <Button onClick={run} disabled={busy}>{busy ? S.copying : S.confirm}</Button>
        </div>
      </div>
    </Modal>
  );
}
