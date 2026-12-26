// OWNER: Member 2 — «تم» / «تخطَّ» / «تراجع» inside the now card (contracts/today_v2.md §1).
import { useRef, useState } from 'react';
import { CheckCheck, SkipForward, Undo2 } from 'lucide-react';
import { Button } from '@/shared/ui';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import type { PrayerDay, UserSettings } from '@/shared/types/entities';
import type { EngineBlock } from './engine/types';
import { applyNowAction, currentRoutineBlock, undoNowAction, type EventStore, type NowAction, type Undo } from './nowActions';
import { occ } from './strings.occurrence';
import { NOW_ACTIONS as S } from './strings.nowActions';

export default function NowActions({ todayISO, day, now }: {
  todayISO: string; day: { blocks: EngineBlock[]; prayer: PrayerDay | undefined; settings: UserSettings }; now: Date;
}) {
  const routines = useRows('routines');
  const events = useRows('events');
  const upsert = useUpsertRow('events');
  const softDelete = useSoftDelete('events');
  const store: EventStore = { save: (row) => upsert.mutateAsync(row), remove: (id) => softDelete.mutateAsync(id) };

  const [last, setLast] = useState<null | { message: string; undo: Undo }>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const lock = useRef(false); // a second tap can arrive before `busy` is rendered

  const block = currentRoutineBlock(day.blocks, events.data ?? [], now, todayISO);
  const routine = (routines.data ?? []).find((r) => r.id === block?.routineId);

  const guard = async (work: () => Promise<void>) => {
    if (lock.current) return;
    lock.current = true;
    setBusy(true);
    setError(null);
    try { await work(); } finally { lock.current = false; setBusy(false); }
  };

  const act = (action: NowAction) => guard(async () => {
    if (!routine) return;
    const res = await applyNowAction(
      { routine, dateISO: todayISO, routines: routines.data ?? [], events: events.data ?? [], prayer: day.prayer, settings: day.settings },
      action, store,
    );
    if (!res.ok) { setError(occ.errors[res.error]); return; }
    setLast({ message: (action.type === 'skip' ? S.skippedMsg : S.doneMsg)(routine.title), undo: res.undo });
  });

  const undo = () => guard(async () => {
    if (!last) return;
    if (await undoNowAction(last.undo, store)) setLast(null);
    else setError(S.undoFailed);
  });

  if (!routine && !last && !error) return null;

  return (
    <div className="space-y-2 pt-1">
      {routine && block && (
        <div className="flex flex-wrap gap-2">
          <Button disabled={busy} aria-label={`${S.done}: ${block.title}`} onClick={() => void act({ type: 'finishNow', now: new Date() })}>
            <CheckCheck size={16} className="me-1 inline" aria-hidden />{S.done}
          </Button>
          <Button variant="ghost" className="border border-brand/30" disabled={busy} aria-label={`${S.skip}: ${block.title}`} onClick={() => void act({ type: 'skip' })}>
            <SkipForward size={16} className="me-1 inline" aria-hidden />{S.skip}
          </Button>
        </div>
      )}
      {last && (
        <div role="status" className="flex flex-wrap items-center justify-between gap-2 rounded-xl bg-brand-light px-3 py-2 text-sm text-brand-dark">
          <span>{last.message}</span>
          <Button variant="ghost" className="!px-3 !py-1" disabled={busy} onClick={() => void undo()}>
            <Undo2 size={14} className="me-1 inline" aria-hidden />{S.undo}
          </Button>
        </div>
      )}
      {error && <div role="alert" className="text-xs text-red-600">{error}</div>}
    </div>
  );
}
