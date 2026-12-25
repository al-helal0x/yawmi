// OWNER: Member 2 — «ورد اليوم» (/quran/today, contract quran_ui.md §4). Numbers and surah names only.
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { Button, Card, PageHeader, Spinner } from '@/shared/ui';
import { SURAH_NAMES } from '@/shared/quran/data';
import { toISODate } from '@/shared/lib/time';
import { useNow } from '@/features/schedule/hooks';
import type { StartResult } from '../engine/quranEngine';
import { WARD as T } from './strings';
import { useWard, type WardApi } from './useWard';
import { blockTest, CANNOT_CONTINUE, parseErrorAyat, parseErrors, promptLabel, promptTest, segmentLabel } from './wardLogic';

const btn = 'border border-brand/30 !px-3 !py-1 !text-sm';

function Options({ other, setOther, ayat, setAyat, withAyat }: { other: boolean; setOther: (v: boolean) => void; ayat: string; setAyat: (v: string) => void; withAyat: boolean }) {
  return (
    <details className="text-sm">
      <summary className="cursor-pointer text-muted">{T.options}</summary>
      <div className="mt-1 space-y-2">
        <label className="flex items-center gap-2"><input type="checkbox" checked={other} onChange={(e) => setOther(e.target.checked)} />{T.other}</label>
        {withAyat && (
          <label className="block"><span className="mb-1 block text-muted">{T.ayatLabel}</span>
            <input dir="ltr" inputMode="numeric" value={ayat} onChange={(e) => setAyat(e.target.value)} className="w-full rounded-xl border border-slate-200 bg-white px-3 py-1.5 text-sm" />
            <span className="text-xs text-muted">{T.ayatHint}</span>
          </label>
        )}
      </div>
    </details>
  );
}

function Item({ id, kind, api, todayISO }: { id: string; kind: 'block' | 'prompt'; api: WardApi; todayISO: string }) {
  const row = api.rowById.get(id);
  const [open, setOpen] = useState(false);
  const [text, setText] = useState('');
  const [hint, setHint] = useState<string | null>(null);
  const [other, setOther] = useState(false);
  const [ayat, setAyat] = useState('');
  const [error, setError] = useState(false);
  if (!row) return null;
  const done = api.done.has(id) && !open;

  const save = async (payload: ReturnType<typeof blockTest>) => {
    const ok = await api.record(payload);
    setError(!ok);
    if (ok) { setOpen(false); setText(''); setAyat(''); setHint(null); }
  };
  const recordErrors = (n: number) => {
    const list = parseErrorAyat(ayat, row.ayah_from, row.ayah_to);
    if (list === null) { setHint(T.ayatHint); return; }
    setHint(null);
    void save(blockTest(id, n, todayISO, new Date(), { other, errorAyat: list }));
  };
  const recordStart = (s: StartResult) => void save(promptTest(id, s, todayISO, new Date(), { other }));

  return (
    <li className="space-y-2 rounded-xl bg-white p-3 shadow-sm">
      <div className="flex items-center justify-between gap-2">
        <span className="font-medium">{kind === 'block' ? segmentLabel(row, SURAH_NAMES) : promptLabel(row, SURAH_NAMES)}</span>
        {done && <span className="rounded-full bg-brand-light px-2 py-0.5 text-xs text-brand-dark">{T.done}</span>}
      </div>
      {done ? (
        <Button variant="ghost" className="!py-0.5 !text-xs" onClick={() => setOpen(true)}>{T.again}</Button>
      ) : kind === 'block' ? (
        <div className="space-y-2">
          <div className="flex flex-wrap items-end gap-1.5">
            <Button disabled={api.isPending} onClick={() => recordErrors(0)}>{T.zero}</Button>
            <label className="block text-sm"><span className="mb-1 block text-xs text-muted">{T.errorsLabel}</span>
              <input dir="ltr" inputMode="numeric" value={text} onChange={(e) => setText(e.target.value)} className="w-20 rounded-xl border border-slate-200 bg-white px-3 py-1.5 text-sm" />
            </label>
            <Button variant="ghost" className={btn} disabled={api.isPending || parseErrors(text) === null} onClick={() => { const n = parseErrors(text); if (n !== null) recordErrors(n); }}>{T.record}</Button>
            <Button variant="ghost" className={btn} disabled={api.isPending} onClick={() => recordErrors(CANNOT_CONTINUE)}>{T.cannotContinue}</Button>
          </div>
          {text.trim() !== '' && parseErrors(text) === null && <p className="text-xs text-muted">{T.errorsHint}</p>}
          <Options other={other} setOther={setOther} ayat={ayat} setAyat={setAyat} withAyat />
        </div>
      ) : (
        <div className="space-y-2">
          <div className="flex flex-wrap gap-1.5">
            {(['direct', 'cued', 'none'] as StartResult[]).map((s) => <Button key={s} variant="ghost" className={btn} disabled={api.isPending} onClick={() => recordStart(s)}>{T.start[s]}</Button>)}
          </div>
          <Options other={other} setOther={setOther} ayat="" setAyat={() => undefined} withAyat={false} />
        </div>
      )}
      {hint && <p role="alert" className="text-xs text-muted">{hint}</p>}
      {error && <p role="alert" className="text-sm text-muted">{T.saveRetry}</p>}
    </li>
  );
}

function Section({ title, ids, kind, api, todayISO }: { title: string; ids: string[]; kind: 'block' | 'prompt'; api: WardApi; todayISO: string }) {
  if (ids.length === 0) return null;
  return (
    <section className="space-y-2" aria-label={title}>
      <h2 className="text-sm font-bold">{title}</h2>
      <ul className="space-y-2">{ids.map((id) => <Item key={id} id={id} kind={kind} api={api} todayISO={todayISO} />)}</ul>
    </section>
  );
}

export default function QuranWardPage() {
  const now = useNow();
  const todayISO = toISODate(now);
  const api = useWard(todayISO);
  if (api.isLoading) return <Spinner />;

  return (
    <div className="space-y-4">
      <PageHeader title={T.title} actions={<Link to="/quran" className="text-sm font-medium text-brand hover:underline">{T.openLibrary}</Link>} />
      {!api.enabled ? (
        <Card className="space-y-2"><p className="text-sm">{T.off}</p><Link to="/quran" className="text-sm font-medium text-brand hover:underline">{T.openLibrary}</Link></Card>
      ) : !api.hasSegments ? (
        <Card className="space-y-2"><p className="text-sm">{T.empty}</p><Link to="/quran" className="text-sm font-medium text-brand hover:underline">{T.addCta}</Link></Card>
      ) : (
        <>
          {api.plan.mode === 'assess' && <p role="status" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">{T.mode.assess}</p>}
          {api.counts.total > 0 ? <p className="text-sm text-muted" role="status">{T.progress(api.counts.done, api.counts.total)}</p> : <p className="text-sm text-muted">{T.nothingToday}</p>}
          <Section title={T.sections.near} ids={api.plan.near} kind="block" api={api} todayISO={todayISO} />
          <Section title={T.sections.block} ids={api.plan.block} kind="block" api={api} todayISO={todayISO} />
          <Section title={T.sections.prompts} ids={api.plan.prompts} kind="prompt" api={api} todayISO={todayISO} />
          <section className="space-y-1" aria-label={T.sections.fresh}>
            <h2 className="text-sm font-bold">{T.sections.fresh}</h2>
            <p className="text-sm text-muted">{api.plan.new_allowed ? T.newAllowed : T.newPaused[api.plan.new_paused_reason ?? ''] ?? ''}</p>
          </section>
        </>
      )}
    </div>
  );
}
