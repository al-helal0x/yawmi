// OWNER: Member 2 — «تأخرت»: duration, preview, fixed/flexible, «طبّق», «تراجع» (contracts/today_v2.md §3).
import { useRef, useState } from 'react';
import { Clock, Undo2 } from 'lucide-react';
import { lateShift } from '@/features/today';
import { Button } from '@/shared/ui';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import type { PrayerDay, UserSettings } from '@/shared/types/entities';
import type { EngineBlock } from './engine/types';
import { formatClock } from './format';
import { applyLate, lateRows, minuteToDate, undoLate } from './lateApply';
import type { EventStore, Undo } from './nowActions';
import { LATE as S } from './strings.lateShift';

const CHOICES = [10, 15, 30];

export default function LateShiftPanel({ todayISO, day }: {
  todayISO: string; day: { blocks: EngineBlock[]; prayer: PrayerDay | undefined; settings: UserSettings };
}) {
  const routines = useRows('routines');
  const events = useRows('events');
  const upsert = useUpsertRow('events');
  const softDelete = useSoftDelete('events');
  const store: EventStore = { save: (row) => upsert.mutateAsync(row), remove: (id) => softDelete.mutateAsync(id) };

  const [openedAt, setOpenedAt] = useState<number | null>(null);   // minute of the day, frozen while previewing
  const [delay, setDelay] = useState<number | null>(null);
  const [custom, setCustom] = useState('');
  const [toggled, setToggled] = useState<Set<string>>(new Set());
  const [undos, setUndos] = useState<Undo[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const lock = useRef(false);

  const rows = lateRows(day.blocks, events.data ?? [], todayISO, toggled);
  const shown = openedAt === null ? [] : rows.filter((r) => r.status === 'planned' && r.end > openedAt).sort((a, b) => a.start - b.start);
  const result = openedAt !== null && delay !== null ? lateShift(rows, openedAt, delay) : null;
  const clock = (m: number) => formatClock(minuteToDate(todayISO, m).toISOString());

  const open = () => {
    const d = new Date();
    setOpenedAt(d.getHours() * 60 + d.getMinutes());
    setDelay(null); setCustom(''); setToggled(new Set()); setError(null);
  };
  const flip = (id: string) => setToggled((p) => {
    const n = new Set(p);
    if (!n.delete(id)) n.add(id);
    return n;
  });
  const typeCustom = (v: string) => {
    setCustom(v);
    const n = Number(v);
    setDelay(Number.isInteger(n) && n >= 1 && n <= 180 ? n : null);
  };

  const guard = async (work: () => Promise<void>) => {
    if (lock.current) return;
    lock.current = true; setBusy(true); setError(null);
    try { await work(); } finally { lock.current = false; setBusy(false); }
  };
  const apply = () => guard(async () => {
    if (!result?.changes.length) return;
    const done = await applyLate(rows, result.changes, {
      dateISO: todayISO, routines: routines.data ?? [], events: events.data ?? [], prayer: day.prayer, settings: day.settings,
    }, store);
    if (!done) { setError(S.applyFailed); return; }
    setUndos(done); setOpenedAt(null);
  });
  const undo = () => guard(async () => {
    const left = await undoLate(undos ?? [], store);
    setUndos(left.length ? left : null);
    if (left.length) setError(S.undoFailed);
  });

  return (
    <div className="space-y-2 pt-1">
      {openedAt === null && !undos && (
        <Button variant="ghost" className="border border-brand/30" onClick={open}><Clock size={16} className="me-1 inline" aria-hidden />{S.open}</Button>
      )}

      {openedAt !== null && (
        <div className="space-y-3 rounded-xl border border-brand/30 p-3">
          <div className="space-y-1.5">
            <div className="text-sm font-medium">{S.durationTitle}</div>
            <div className="flex flex-wrap items-center gap-2">
              {CHOICES.map((n) => (
                <Button key={n} variant={delay === n && !custom ? undefined : 'ghost'} className="border border-brand/30 !px-3 !py-1"
                  aria-pressed={delay === n && !custom} onClick={() => { setCustom(''); setDelay(n); }}>{S.minutes(n)}</Button>
              ))}
              <input type="number" min={1} max={180} inputMode="numeric" value={custom} onChange={(e) => typeCustom(e.target.value)}
                aria-label={S.other} placeholder={S.other} className="w-48 rounded-lg border border-slate-200 bg-surface px-2 py-1 text-sm" />
            </div>
          </div>

          {result && (
            <div className="space-y-1.5">
              <div className="text-sm font-medium">{S.previewTitle}</div>
              <ul className="space-y-1">
                {shown.map((r) => {
                  const change = result.changes.find((c) => c.id === r.id);
                  return (
                    <li key={r.id} className="flex flex-wrap items-center gap-2 text-sm">
                      <span className="min-w-0 flex-1 truncate">{r.block.title}</span>
                      <span className="text-xs text-muted tabular-nums" dir="ltr">{clock(r.start)} – {clock(r.end)}</span>
                      {change && <span className="rounded bg-brand-light px-1.5 text-xs font-medium text-brand-dark tabular-nums" dir="ltr">{clock(change.start)} – {clock(change.end)}</span>}
                      {result.noFit.includes(r.id) && <span className="text-xs text-muted">{S.noFit}</span>}
                      <button type="button" disabled={!r.canToggle || busy} aria-label={S.toggle(r.block.title)} aria-pressed={r.fixed} onClick={() => flip(r.id)}
                        className="rounded-full border border-slate-200 px-2 py-0.5 text-xs disabled:opacity-50">{r.fixed ? S.fixed : S.flexible}</button>
                    </li>
                  );
                })}
              </ul>
              {result.changes.length === 0 && <p className="text-sm text-muted">{S.nothing}</p>}
            </div>
          )}

          <div className="flex gap-2">
            <Button disabled={busy || !result?.changes.length} onClick={() => void apply()}>{S.apply}</Button>
            <Button variant="ghost" disabled={busy} onClick={() => setOpenedAt(null)}>{S.close}</Button>
          </div>
        </div>
      )}

      {undos && (
        <div role="status" className="flex flex-wrap items-center justify-between gap-2 rounded-xl bg-brand-light px-3 py-2 text-sm text-brand-dark">
          <span>{S.applied}</span>
          <Button variant="ghost" className="!px-3 !py-1" disabled={busy} onClick={() => void undo()}><Undo2 size={14} className="me-1 inline" aria-hidden />{S.undo}</Button>
        </div>
      )}
      {error && <div role="alert" className="text-xs text-red-600">{error}</div>}
    </div>
  );
}
