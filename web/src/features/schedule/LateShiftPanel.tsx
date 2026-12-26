// OWNER: Member 2 — «تأخرت»: duration, preview, fixed/flexible, «طبّق», «تراجع» (contracts/today_v2.md §3).
import { useEffect, useRef, useState } from 'react';
import { Undo2 } from 'lucide-react';
import { lateShift } from '@/features/today';
import { Button } from '@/shared/ui';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import type { PrayerDay, UserSettings } from '@/shared/types/entities';
import type { EngineBlock } from './engine/types';
import { formatClock } from './format';
import { applyLate, lateRows, minuteToDate, undoLate } from './lateApply';
import type { EventStore, Undo } from './nowActionsStore';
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
  const [other, setOther] = useState(false);
  useEffect(() => {
    if (openedAt === null) return;
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') setOpenedAt(null); };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [openedAt]);

  const rows = lateRows(day.blocks, events.data ?? [], todayISO, toggled);
  const shown = openedAt === null ? [] : rows.filter((r) => r.status === 'planned' && r.end > openedAt).sort((a, b) => a.start - b.start);
  const result = openedAt !== null && delay !== null ? lateShift(rows, openedAt, delay) : null;
  const clock = (m: number) => formatClock(minuteToDate(todayISO, m).toISOString());

  const open = () => {
    const d = new Date();
    setOpenedAt(d.getHours() * 60 + d.getMinutes());
    setDelay(null); setCustom(''); setOther(false); setToggled(new Set()); setError(null);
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

  const chip = (on: boolean) => `min-h-11 rounded-xl border text-sm ${on ? 'border-2 border-brand bg-brand-light font-bold text-brand' : 'border-line'}`;

  return (
    <div className="contents">
      {openedAt === null && !undos && (
        <Button variant="ghost" className="order-2 min-h-11 flex-1 border border-white !text-white hover:!bg-brand-dark" onClick={open}>{S.open}</Button>
      )}

      {openedAt !== null && (
        <div className="fixed inset-0 z-[60] flex items-end justify-center text-ink sm:items-center" role="dialog" aria-modal="true" aria-label={S.durationTitle}>
          <button type="button" tabIndex={-1} className="absolute inset-0 bg-ink/70" aria-label={S.close} onClick={() => setOpenedAt(null)} />
          <div className="relative mx-4 mb-4 flex max-h-[90%] w-full flex-col gap-3 overflow-y-auto rounded-[24px] bg-surface p-4 pt-5 sm:max-w-sm">
            <h2 className="text-[19px] font-bold">{S.durationTitle}</h2>
            <div className="grid grid-cols-4 gap-2">
              {CHOICES.map((n) => (
                <button type="button" key={n} autoFocus={n === CHOICES[0]} className={chip(!other && delay === n)} aria-pressed={!other && delay === n}
                  onClick={() => { setOther(false); setCustom(''); setDelay(n); }}>{S.minutes(n)}</button>
              ))}
              <button type="button" className={chip(other)} aria-pressed={other} onClick={() => { setOther(true); typeCustom(custom); }}>{S.other}</button>
            </div>
            {other && <input type="number" min={1} max={180} inputMode="numeric" value={custom} onChange={(e) => typeCustom(e.target.value)}
              aria-label={S.otherHint} placeholder={S.otherHint} className="min-h-11 rounded-xl border border-line px-3 text-sm" />}
            {result && (
              <div>
                <div className="text-sm font-bold">{S.previewTitle}</div>
                <ul>
                  {shown.map((r) => {
                    const change = result.changes.find((c) => c.id === r.id);
                    return (
                      <li key={r.id} className="flex min-h-11 items-center gap-2 text-sm">
                        <span className="min-w-0 flex-1 truncate">{r.block.title}</span>
                        <button type="button" disabled={!r.canToggle || busy} aria-label={S.toggle(r.block.title)} aria-pressed={r.fixed} onClick={() => flip(r.id)}
                          className="min-h-11 min-w-11 text-[13px] text-muted">{result.noFit.includes(r.id) ? S.noFit : r.fixed ? S.fixed : change ? S.flexible : S.same}</button>
                        <span className="text-[13px] text-muted tabular-nums" dir="ltr">
                          {change ? `${clock(change.start)}–${clock(change.end)} ← ${clock(r.start)}–${clock(r.end)}` : clock(r.start)}
                        </span>
                      </li>
                    );
                  })}
                </ul>
                {result.changes.length === 0 && <p className="text-sm text-muted">{S.nothing}</p>}
              </div>
            )}
            <p className="text-[13px] text-muted">{S.note}</p>
            {error && <div role="alert" className="text-xs text-red-600">{error}</div>}
            <div className="flex gap-2">
              <Button className="min-h-11 flex-1" disabled={busy || !result?.changes.length} onClick={() => void apply()}>{S.apply}</Button>
              <Button variant="ghost" className="min-h-11 flex-1 !bg-fill !text-ink" disabled={busy} onClick={() => setOpenedAt(null)}>{S.close}</Button>
            </div>
          </div>
        </div>
      )}

      {undos && (
        <div role="status" className="order-4 flex w-full flex-wrap items-center justify-between gap-2 rounded-xl bg-brand-light px-3 py-2 text-sm text-brand-dark">
          <span>{S.applied}</span>
          <Button variant="ghost" className="!px-3 !py-1" disabled={busy} onClick={() => void undo()}><Undo2 size={14} className="me-1 inline" aria-hidden />{S.undo}</Button>
        </div>
      )}
      {error && openedAt === null && <div role="alert" className="order-4 w-full rounded-lg bg-surface px-2 py-1 text-xs text-red-600">{error}</div>}
    </div>
  );
}
