// OWNER: Member 2 — copy one weekday's routines onto other weekdays.
import { useState } from 'react';
import { Button } from '@/shared/ui';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { useUpdateRow } from './useUpdateRow';
import type { Routine } from '@/shared/types/entities';
import Modal from './Modal';
import { Toggle } from './formControls';
import { WEEKDAY_AR } from './format';
import { copyPayloads, nextSortOrder, sortRoutines } from './routineDraft';
import { legCopyPayload, legIdsOf, legsOf, LEG_SIDES, withoutLegs } from './routineTrips';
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
  const update = useUpdateRow('routines');
  const del = useSoftDelete('routines');

  const toggle = (n: number) => setTargets((t) => (t.includes(n) ? t.filter((x) => x !== n) : [...t, n]));

  const run = async () => {
    if (!targets.length) return setMsg(S.pick);
    if (!source.length) return setMsg(S.nothing);
    setBusy(true); setMsg(null);
    try {
      const everyRow = all.data ?? [];
      const rows = withoutLegs(everyRow); // trip legs (rule T) are not routines of a day: they follow their anchor
      for (const day of targets) {
        if (replace) {
          // Phase 3: a routine that also runs on other weekdays only loses THIS weekday; deleting it would wipe the other days too.
          // A routine that is deleted takes its trip legs with it.
          await Promise.all(rows.filter((r) => routineDays(r).includes(day)).map(async (r) => {
            const rest = routineDays(r).filter((n) => n !== day);
            const change = rest.length ? setRoutineDays(r, rest) : null;
            if (change) return update.mutateAsync({ id: r.id, patch: change });
            await del.mutateAsync(r.id);
            for (const id of legIdsOf(everyRow, r.id)) await del.mutateAsync(id);
          }));
        }
        const first = replace ? 1 : nextSortOrder(rows, day);
        const sorted = [...source].sort(sortRoutines);
        const payloads = copyPayloads(source, day, first); // same order as `sorted`
        for (let i = 0; i < payloads.length; i++) {
          const id = crypto.randomUUID();
          await upsert.mutateAsync({ id, ...payloads[i] }); // sequential keeps sort_order stable
          // the copy carries its trips (durations as they are on the source weekday); a paused leg is not copied
          const legs = legsOf(everyRow, sorted[i].id);
          for (const s of LEG_SIDES) {
            const leg = legs[s];
            const p = leg ? legCopyPayload(leg, fromDay, day, id, payloads[i].sort_order) : null;
            if (p) await upsert.mutateAsync({ id: crypto.randomUUID(), ...p });
          }
        }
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
