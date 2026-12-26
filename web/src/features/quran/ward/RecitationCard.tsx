// OWNER: Member 2 — one segment of the session. The text stays hidden until «اكشف للتصحيح»; it is shown exactly as loaded.
import { useState } from 'react';
import { Button, Card } from '@/shared/ui';
import { SURAH_NAMES } from '@/shared/quran/data';
import type { QuranSegmentRow } from '@/shared/types/entities';
import { loadAyat } from '../reader/quranText';
import type { StartResult } from '../engine/quranEngine';
import { toggleAyah, type ItemKind } from './session';
import { WARD as T } from './strings';
import { blockTest, CANNOT_CONTINUE, parseErrorAyat, parseErrors, promptLabel, promptTest, segmentLabel, type TestPayload } from './wardLogic';

const btn = 'min-h-11 min-w-11 border border-brand/30';

export default function RecitationCard({ row, kind, todayISO, busy, onRecord }: {
  row: QuranSegmentRow; kind: ItemKind; todayISO: string; busy: boolean; onRecord: (p: TestPayload) => void;
}) {
  const [ayat, setAyat] = useState<string[] | null>(null);
  const [shown, setShown] = useState(false);
  const [load, setLoad] = useState<'idle' | 'loading' | 'failed'>('idle');
  const [marked, setMarked] = useState<number[]>([]);
  const [typedAyat, setTypedAyat] = useState('');
  const [count, setCount] = useState<string | null>(null);
  const [more, setMore] = useState(false);
  const [other, setOther] = useState(false);
  const [hint, setHint] = useState<string | null>(null);
  const prompt = kind === 'prompts';

  const reveal = async () => {
    setShown(true);
    if (ayat) return;
    setLoad('loading');
    try { setAyat(await loadAyat(row.surah, row.ayah_from, row.ayah_to)); setLoad('idle'); } catch { setLoad('failed'); }
  };

  const record = (errors: number) => {
    // Typed numbers are the fallback for when the text is unavailable.
    const list = load === 'failed' ? parseErrorAyat(typedAyat, row.ayah_from, row.ayah_to) : marked;
    if (list === null) return setHint(T.ayatHint);
    setHint(null);
    onRecord(blockTest(row.id, errors, todayISO, new Date(), { other, errorAyat: errors === 0 ? [] : list }));
  };

  const countText = count ?? (marked.length ? String(marked.length) : '');
  const parsed = parseErrors(countText);

  return (
    <Card className="space-y-3">
      <div>
        <div className="text-xs text-muted">{T.sections[kind]}</div>
        <div className="font-medium">{prompt ? promptLabel(row, SURAH_NAMES) : segmentLabel(row, SURAH_NAMES)}</div>
      </div>

      {prompt ? (
        <div className="flex flex-wrap gap-2">
          {(['direct', 'cued', 'none'] as StartResult[]).map((s) => (
            <Button key={s} variant="ghost" className={btn} disabled={busy} onClick={() => onRecord(promptTest(row.id, s, todayISO, new Date(), { other }))}>{T.start[s]}</Button>
          ))}
        </div>
      ) : (
        <>
          <Button variant="ghost" className={btn} aria-expanded={shown} onClick={() => (shown ? setShown(false) : void reveal())}>{shown ? T.hide : T.reveal}</Button>
          {shown && load === 'loading' && <p role="status" className="text-sm text-muted">{T.textLoading}</p>}
          {shown && load === 'failed' && (
            <div className="space-y-1">
              <p role="status" className="text-sm text-muted">{T.textUnavailable}</p>
              <label className="block text-sm"><span className="mb-1 block text-muted">{T.ayatLabel}</span>
                <input dir="ltr" inputMode="numeric" value={typedAyat} onChange={(e) => setTypedAyat(e.target.value)} className="min-h-11 w-full rounded-xl border border-slate-200 bg-white px-3 text-sm" />
              </label>
            </div>
          )}
          {shown && ayat && (
            <>
              <p className="text-xs text-muted">{T.markHint}</p>
              <ol className="space-y-1">
                {ayat.map((text, i) => {
                  const n = row.ayah_from + i;
                  const on = marked.includes(n);
                  return (
                    <li key={n}>
                      <button type="button" aria-pressed={on} onClick={() => { setMarked((m) => toggleAyah(m, n)); setCount(null); }}
                        className={`flex min-h-11 w-full items-start gap-2 rounded-lg px-2 py-1 text-start ${on ? 'bg-amber-100' : 'hover:bg-canvas'}`}>
                        <span className="flex-1 text-2xl leading-loose" style={{ fontFamily: 'AmiriQuran, serif' }}>{text}</span>
                        <span className="pt-2 text-xs text-muted tabular-nums">{n}</span>
                      </button>
                    </li>
                  );
                })}
              </ol>
            </>
          )}

          <div role="group" aria-label={T.errorsLabel} className="flex flex-wrap gap-2">
            {[0, 1, 2, 3].map((n) => <Button key={n} variant="ghost" className={btn} disabled={busy} onClick={() => record(n)}>{n}</Button>)}
            <Button variant="ghost" className={btn} aria-expanded={more} onClick={() => setMore((v) => !v)}>{T.more}</Button>
            <Button variant="ghost" className={btn} disabled={busy} onClick={() => record(CANNOT_CONTINUE)}>{T.cannotContinue}</Button>
          </div>
          {(more || marked.length > 0) && (
            <div className="flex flex-wrap items-end gap-2">
              <label className="block text-sm"><span className="mb-1 block text-xs text-muted">{T.errorsLabel}</span>
                <input dir="ltr" inputMode="numeric" value={countText} onChange={(e) => setCount(e.target.value)} className="min-h-11 w-24 rounded-xl border border-slate-200 bg-white px-3 text-sm" />
              </label>
              <Button className="min-h-11" disabled={busy || parsed === null} onClick={() => { if (parsed !== null) record(parsed); }}>{T.record}</Button>
              {countText.trim() !== '' && parsed === null && <p className="text-xs text-muted">{T.errorsHint}</p>}
            </div>
          )}
        </>
      )}

      <label className="flex min-h-11 items-center gap-2 text-sm"><input type="checkbox" checked={other} onChange={(e) => setOther(e.target.checked)} />{T.other}</label>
      {hint && <p role="alert" className="text-xs text-muted">{hint}</p>}
    </Card>
  );
}
