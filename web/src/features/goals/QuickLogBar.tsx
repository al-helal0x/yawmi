// Member 3 (phase 3b §9) — quick log on a goal card: preset minutes (one tap) + a custom minutes field.
import { useState } from 'react';
import type { Goal } from '@/shared/types/entities';
import { useSaveActivity } from './hooks';
import { parseQuickMinutes, parseQuickPages, QUICK_MINUTES, quickLogPayload } from './quickLog';
import { usesPages } from './pace';
import { pagesStrings as ps } from './strings.pages';
import { strings as s } from './strings';

export default function QuickLog({ goal, todayMin }: { goal: Goal; todayMin: number }) {
  const save = useSaveActivity();
  const [custom, setCustom] = useState('');
  const [pages, setPages] = useState('');
  const [err, setErr] = useState('');
  const [saved, setSaved] = useState<number | null>(null);
  const [savedPages, setSavedPages] = useState<number | null>(null);

  const log = (m: number) => {
    setErr('');
    const p = usesPages(goal) ? parseQuickPages(pages) : { ok: true, pages: null };
    if (!p.ok) return setErr(ps.quickPagesInvalid);
    save.mutate(quickLogPayload(goal, m, new Date(), p.pages), {
      onSuccess: () => { setSaved(m); setSavedPages(p.pages); setCustom(''); setPages(''); },
      onError: (e) => setErr(e instanceof Error ? e.message : String(e)),
    });
  };
  const submitCustom = () => {
    const m = parseQuickMinutes(custom);
    if (m == null) return setErr(s.quickInvalid);
    log(m);
  };
  const chip = 'min-h-11 min-w-11 rounded-xl border border-line bg-surface px-3 text-[13px] font-medium text-brand hover:bg-brand-light disabled:opacity-50';

  return (
    <div data-testid={`quicklog-${goal.id}`}>
      <div className="flex flex-wrap items-center gap-1.5">
        <span className="text-xs text-muted">{s.quickLog}</span>
        {QUICK_MINUTES.map((m) => <button key={m} type="button" className={chip} disabled={save.isPending} onClick={() => log(m)} aria-label={`${s.quickLog} ${m}`}>{s.quickMin(m)}</button>)}
        <form className="flex items-center gap-1" onSubmit={(e) => { e.preventDefault(); submitCustom(); }}>
          <input value={custom} onChange={(e) => { setCustom(e.target.value); setErr(''); }} inputMode="numeric" placeholder={s.quickCustom} aria-label={s.quickCustom} dir="ltr"
            className="min-h-11 w-16 rounded-xl border border-line px-2 text-[13px] outline-none focus:border-brand" />
          <button type="submit" className={chip} disabled={save.isPending || !custom.trim()}>{s.quickAdd}</button>
        </form>
        {usesPages(goal) && (
          <input value={pages} onChange={(e) => { setPages(e.target.value); setErr(''); }} inputMode="numeric" placeholder={ps.quickPages} aria-label={ps.quickPages} dir="ltr"
            className="min-h-11 w-28 rounded-xl border border-line px-2 text-[13px] outline-none focus:border-brand" />
        )}
      </div>
      <div className="mt-1 flex flex-wrap gap-3 text-xs">
        {todayMin > 0 && <span className="text-muted" data-testid="goal-today">{s.quickToday(todayMin)}</span>}
        {saved != null && !err && <span className="text-brand" role="status">{savedPages != null ? ps.quickSavedPages(saved, savedPages) : s.quickSaved(saved)}</span>}
        {err && <span className="text-red-600" role="alert">{err}</span>}
      </div>
    </div>
  );
}
