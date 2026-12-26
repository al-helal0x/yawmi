// OWNER: Member 2 — the recitation session (/quran/today, contracts/quran_reader.md §4): one segment at a time.
import { useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { Button, Card, PageHeader, Spinner } from '@/shared/ui';
import { SURAH_NAMES } from '@/shared/quran/data';
import { toISODate } from '@/shared/lib/time';
import { useNow } from '@/features/schedule/hooks';
import RecitationCard from './RecitationCard';
import { orderQueue, parseSurah, planQueue, postpone, surahQueue } from './session';
import { WARD as T } from './strings';
import { useWard, type WardApi } from './useWard';
import type { TestPayload } from './wardLogic';

const link = 'text-sm font-medium text-brand hover:underline';

function Session({ api, surah, todayISO }: { api: WardApi; surah: number | null; todayISO: string }) {
  const [postponed, setPostponed] = useState<string[]>([]);
  /** Tests recorded in this session, newest last. */
  const [recorded, setRecorded] = useState<{ testId: string; itemId: string }[]>([]);
  const [failed, setFailed] = useState<'save' | 'undo' | null>(null);

  const queue = surah === null ? planQueue(api.plan) : surahQueue([...api.rowById.values()], surah);
  const done = surah === null ? api.done : new Set(recorded.map((r) => r.itemId));
  const left = orderQueue(queue, postponed).filter((i) => !done.has(i.id) && api.rowById.has(i.id));
  const current = left[0];
  const doneCount = queue.filter((i) => done.has(i.id)).length;

  const onRecord = async (itemId: string, p: TestPayload) => {
    setFailed(null);
    const testId = await api.record(p);
    if (testId === null) return setFailed('save');
    setRecorded((r) => [...r, { testId, itemId }]);
  };
  const onUndo = async () => {
    const last = recorded[recorded.length - 1];
    if (!last) return;
    setFailed(null);
    if (!(await api.undo(last.testId))) return setFailed('undo');
    setRecorded((r) => r.slice(0, -1));
  };

  if (queue.length === 0) return <p role="status" className="text-sm text-muted">{surah === null ? T.nothingToday : T.surahEmpty}</p>;

  return (
    <div className="space-y-3">
      <div className="space-y-1">
        <p className="text-sm text-muted" role="status">{T.progress(doneCount, queue.length)}</p>
        <div role="progressbar" aria-label={T.progressLabel} aria-valuemin={0} aria-valuemax={queue.length} aria-valuenow={doneCount} className="h-2 overflow-hidden rounded-full bg-slate-100">
          <div className="h-full bg-brand" style={{ width: `${(doneCount / queue.length) * 100}%` }} />
        </div>
      </div>

      {current
        ? <RecitationCard key={current.id} row={api.rowById.get(current.id)!} kind={current.kind} todayISO={todayISO} busy={api.isPending} onRecord={(p) => void onRecord(current.id, p)} />
        : <Card><p className="text-sm">{T.sessionDone}</p></Card>}

      <div className="flex gap-2">
        {current && <Button variant="ghost" className="min-h-11" disabled={left.length < 2 || api.isPending} onClick={() => setPostponed((x) => postpone(x, current.id))}>{T.postpone}</Button>}
        {recorded.length > 0 && <Button variant="ghost" className="min-h-11" disabled={api.isPending} onClick={() => void onUndo()}>{T.undo}</Button>}
      </div>
      {failed && <p role="alert" className="text-sm text-muted">{failed === 'save' ? T.saveRetry : T.undoRetry}</p>}
    </div>
  );
}

export default function QuranWardPage() {
  const now = useNow();
  const todayISO = toISODate(now);
  const api = useWard(todayISO);
  const [params] = useSearchParams();
  const surah = parseSurah(params.get('surah'));
  if (api.isLoading) return <Spinner />;

  return (
    <div className="space-y-4">
      <PageHeader title={surah === null ? T.title : T.surahTitle(SURAH_NAMES[surah - 1])} actions={<Link to="/quran" className={link}>{T.openLibrary}</Link>} />
      {!api.enabled ? (
        <Card className="space-y-2"><p className="text-sm">{T.off}</p><Link to="/quran" className={link}>{T.openLibrary}</Link></Card>
      ) : !api.hasSegments ? (
        <Card className="space-y-2"><p className="text-sm">{T.empty}</p><Link to="/quran" className={link}>{T.addCta}</Link></Card>
      ) : (
        <>
          {api.plan.mode === 'assess' && <p role="status" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">{T.mode.assess}</p>}
          <Session key={`${surah}-${todayISO}`} api={api} surah={surah} todayISO={todayISO} />
          {surah === null ? (
            <section className="space-y-1" aria-label={T.sections.fresh}>
              <h2 className="text-sm font-bold">{T.sections.fresh}</h2>
              <p className="text-sm text-muted">{api.plan.new_allowed ? T.newAllowed : T.newPaused[api.plan.new_paused_reason ?? ''] ?? ''}</p>
            </section>
          ) : <Link to="/quran/today" className={link}>{T.wholeWard}</Link>}
        </>
      )}
    </div>
  );
}
