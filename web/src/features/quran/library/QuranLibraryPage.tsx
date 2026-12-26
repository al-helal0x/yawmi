// Member 3 (phase 4, rounds G, H) — «محفوظي» (/quran): today's ward, the juz map, surahs (neediest first), then adding and settings.
// Numbers and surah names only.
import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { Button, EmptyState, Input, Spinner } from '@/shared/ui';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import { toISODate } from '@/shared/lib/time';
import { QURAN_ROWS, SURAH_NAMES } from '@/shared/quran/data';
import { useSaveSettings, useUserSettings } from '../../settings/useSettings';
import { Chip, ErrorNote, Select, cardClass } from '../../ideas/ui';
import { toEngineSegments, toEngineTests } from '../ward/wardLogic';
import { useWard } from '../ward/useWard';
import { planQueue } from '../ward/session';
import { BAND_NAME, BAND_STYLE } from './bands';
import { barParts, juzSpan } from './surahBars';
import { surahDetail } from './surahDetail';
import { overview, type Band } from './strength';
import { prepareAdd, surahLengths } from './addMemorized';
import { DISABLE_VALUE, LIMITS, NUMERIC_KEYS, effectiveSettings, enableValue, formOf, isEnabled, mergeSettings, type NumericKey, type SettingsForm } from './settings';
import { strings as s } from './strings';

const LENGTHS = surahLengths(QURAN_ROWS);
const LABEL: Record<NumericKey, string> = { near_min: s.nearMin, far_min: s.farMin, sec_per_page: s.secPerPage };

export default function QuranLibraryPage() {
  const { settings, isLoading } = useUserSettings();
  const enabled = isEnabled(settings.quran);
  if (isLoading) return <Spinner />;
  return (
    <div className="mx-auto max-w-3xl space-y-3">
      <header className="flex items-center justify-between gap-2">
        <h1 className="text-[22px] font-bold">{s.title}</h1>
        <Link to="/quran/read" className="inline-flex min-h-11 items-center rounded-xl px-3 text-[13px] font-medium text-brand">{s.mushafLink}</Link>
      </header>
      {enabled ? <Memorized /> : <OffCard />}
    </div>
  );
}

const NONE_STYLE = 'bg-track text-ink';
const FOOT = 'min-h-[52px] rounded-xl border border-line bg-surface px-3 text-[15px] text-ink hover:bg-fill';

function Memorized() {
  const today = toISODate(new Date());
  const { settings } = useUserSettings();
  const segs = useRows('quran_segments');
  const tests = useRows('quran_tests');
  const [panel, setPanel] = useState<'add' | 'settings' | null>(null);
  const view = useMemo(
    () => overview(
      // toEngineSegments keeps the live rows but not `ayah_to`, which the juz map needs
      toEngineSegments(segs.data ?? []).map((g) => ({ ...g, ayah_to: (segs.data ?? []).find((r) => r.id === g.id)?.ayah_to ?? g.ayah_from })),
      toEngineTests(tests.data ?? []), today, settings.quran,
    ),
    [segs.data, tests.data, today, settings.quran],
  );
  const toggle = (p: 'add' | 'settings') => setPanel((cur) => (cur === p ? null : p));
  return (
    <>
      <WardCard today={today} />
      {segs.isLoading || tests.isLoading ? <Spinner /> : (
        <>
          <JuzMap juz={view.juz} />
          <SurahList surahs={view.surahs} today={today} />
        </>
      )}
      <div className="flex gap-2">
        <button type="button" className={`${FOOT} flex-[2]`} aria-expanded={panel === 'add'} onClick={() => toggle('add')}>{s.addCta}</button>
        <button type="button" className={`${FOOT} flex-1`} aria-expanded={panel === 'settings'} onClick={() => toggle('settings')}>{s.settingsTitle}</button>
      </div>
      {panel === 'add' && <AddCard />}
      {panel === 'settings' && <SettingsCard />}
    </>
  );
}

function WardCard({ today }: { today: string }) {
  const { isLoading, hasSegments, counts, plan, done, rowById } = useWard(today);
  const next = planQueue(plan).find((i) => !done.has(i.id));
  const row = next ? rowById.get(next.id) : undefined;
  // a recall prompt names only where to start (quran_ui.md §4), so its end is not shown
  const nextText = row ? s.nextAyat(SURAH_NAMES[row.surah - 1], row.ayah_from, next?.kind === 'prompts' ? row.ayah_from : row.ayah_to) : null;
  const hasWard = hasSegments && counts.total > 0;
  return (
    <section className="flex flex-col gap-2 rounded-2xl bg-brand p-4 text-white">
      <h2 className="text-[13px]">{hasWard ? `${s.todayLink} · ${s.wardDone(counts.done, counts.total)}` : s.todayLink}</h2>
      {isLoading ? <Spinner /> : !hasWard ? <p className="text-[19px] font-bold">{s.wardNone}</p> : (
        <>
          <p className="text-[19px] font-bold">{nextText ?? s.wardComplete}</p>
          <p className="text-xs">{s.wardCounts(counts.near, counts.block, counts.prompts)}</p>
          <Link to="/quran/today" className="flex min-h-12 items-center justify-center rounded-xl bg-surface px-4 text-[15px] font-bold text-brand">
            {!nextText ? s.openWard : counts.done > 0 ? s.continueRecite : s.startRecite}
          </Link>
        </>
      )}
    </section>
  );
}

function JuzMap({ juz }: { juz: (Band | null)[] }) {
  return (
    <section className={`${cardClass} space-y-2 px-4 py-3.5`}>
      <h2 className="text-[15px] font-bold">{s.juzTitle}</h2>
      <ol className="grid grid-cols-10 gap-[5px]">
        {juz.map((band, i) => {
          const label = s.juzLabel(i + 1, band ? BAND_NAME[band] : s.none);
          return (
            <li key={i} data-testid="juz" aria-label={label} title={label} className={`flex aspect-square items-center justify-center rounded-lg text-xs ${band ? BAND_STYLE[band] : NONE_STYLE}`}>
              {i + 1}
            </li>
          );
        })}
      </ol>
      <ul className="flex flex-wrap gap-3 text-xs">
        {(Object.keys(BAND_NAME) as Band[]).map((b) => (
          <li key={b} className="flex items-center gap-1.5"><span aria-hidden className={`h-3 w-3 rounded ${BAND_STYLE[b]}`} />{BAND_NAME[b]}</li>
        ))}
      </ul>
    </section>
  );
}

function SurahList({ surahs, today }: { surahs: { surah: number; band: Band }[]; today: string }) {
  const { data: segments = [] } = useRows('quran_segments');
  const { data: tests = [] } = useRows('quran_tests');
  const { settings } = useUserSettings();
  const cards = useMemo(
    () => surahs.map(({ surah, band }) => ({ surah, band, segments: surahDetail(surah, segments, tests, today, settings.quran).segments })),
    [surahs, segments, tests, today, settings.quran],
  );
  return (
    <section className="space-y-3">
      <h2 className="text-[13px] font-bold text-muted">{s.listTitle}</h2>
      {cards.length === 0 ? <div className={cardClass}><EmptyState title={s.empty} hint={s.emptyHint} /></div> : (
        <ul className="space-y-3">
          {cards.map(({ surah, band, segments: own }) => {
            const span = juzSpan(own);
            return (
              <li key={surah} data-testid="surah-group">
                <Link to={`/quran/surah/${surah}`} className={`${cardClass} block space-y-2 px-4 py-3.5 hover:bg-fill`}>
                  <span className="flex items-baseline justify-between gap-2">
                    <span className="text-base font-bold">{SURAH_NAMES[surah - 1]}</span>
                    {span && <span className="text-[13px] text-muted">{span[0] === span[1] ? s.juzOne(span[0]) : s.juzRange(span[0], span[1])}</span>}
                  </span>
                  <span aria-hidden className="flex h-2.5 overflow-hidden rounded-full bg-track">
                    {barParts(own).map((part) => <span key={part.band} className={BAND_STYLE[part.band]} style={{ flex: part.halves }} />)}
                  </span>
                  {/* the colour always comes with its name, here for screen readers; the legend above shows it */}
                  <span className="sr-only">{BAND_NAME[band]} · {s.count(own.length)}</span>
                </Link>
              </li>
            );
          })}
        </ul>
      )}
    </section>
  );
}

function OffCard() {
  const { save, isPending, error } = useSaveSettings();
  return (
    <div className={`${cardClass} space-y-3 p-4`}>
      <h2 className="text-[15px] font-bold">{s.offTitle}</h2>
      <p className="text-sm text-muted">{s.offBody}</p>
      <ErrorNote error={error} />
      <Button className="min-h-11" disabled={isPending} onClick={() => { void save({ quran: enableValue() }); }}>{s.enable}</Button>
    </div>
  );
}

function SettingsCard() {
  const { settings } = useUserSettings();
  const { save, isPending, error } = useSaveSettings();
  const [form, setForm] = useState<SettingsForm>(formOf(effectiveSettings(settings.quran)));
  const [bad, setBad] = useState<NumericKey | null>(null);
  const [done, setDone] = useState(false);

  const onSave = async () => {
    const r = mergeSettings(settings.quran, form);
    if (!r.ok) { setBad(r.field); return; }
    setBad(null);
    await save({ quran: r.value });
    setDone(true);
  };
  const toggleDow = (d: number) => { setDone(false); setForm((f) => ({ ...f, rest_dow: f.rest_dow.includes(d) ? f.rest_dow.filter((x) => x !== d) : [...f.rest_dow, d] })); };
  return (
    <div className={`${cardClass} space-y-3 p-4`}>
      <h2 className="text-[15px] font-bold">{s.settingsTitle}</h2>
      <div className="grid gap-3 sm:grid-cols-3">
        {NUMERIC_KEYS.map((k) => (
          <div key={k}>
            <Input label={LABEL[k]} type="number" dir="ltr" inputMode="numeric" min={LIMITS[k].min} max={LIMITS[k].max} value={form[k]} onChange={(e) => { setDone(false); setForm({ ...form, [k]: e.target.value }); }} />
            {bad === k && <div className="mt-1 text-xs text-muted" role="status">{s.fieldInvalid(LIMITS[k].min, LIMITS[k].max)}</div>}
          </div>
        ))}
      </div>
      <div>
        <span className="mb-1 block text-sm text-muted">{s.restDays}</span>
        <div className="flex flex-wrap gap-2" role="group" aria-label={s.restDays}>
          {s.dow.map((name, i) => <Chip key={name} active={form.rest_dow.includes(i + 1)} onClick={() => toggleDow(i + 1)}>{name}</Chip>)}
        </div>
      </div>
      <ErrorNote error={error} />
      <div className="flex flex-wrap items-center gap-3">
        <Button className="min-h-11" disabled={isPending} onClick={() => { void onSave(); }}>{s.save}</Button>
        {done && <span className="text-sm text-brand" role="status">{s.saved}</span>}
        <span className="grow" />
        <Button variant="ghost" className="min-h-11" disabled={isPending} onClick={() => { void save({ quran: DISABLE_VALUE }); }}>{s.disable}</Button>
      </div>
      <p className="text-xs text-muted">{s.disableNote}</p>
    </div>
  );
}

function AyahSelect({ label, surah, ayah, onSurah, onAyah }: { label: string; surah: number; ayah: number; onSurah: (n: number) => void; onAyah: (n: number) => void }) {
  return (
    <fieldset className="grid grid-cols-2 gap-3">
      <legend className="mb-1 text-sm font-medium">{label}</legend>
      <Select label={s.surah} value={surah} onChange={(e) => { const n = Number(e.target.value); onSurah(n); onAyah(Math.min(ayah, LENGTHS[n - 1])); }}>
        {SURAH_NAMES.map((n, i) => <option key={n} value={i + 1}>{i + 1}. {n}</option>)}
      </Select>
      <Input label={s.ayah} type="number" dir="ltr" inputMode="numeric" min={1} max={LENGTHS[surah - 1]} value={ayah} onChange={(e) => onAyah(Number(e.target.value))} />
    </fieldset>
  );
}

function AddCard() {
  const { data: segments = [] } = useRows('quran_segments');
  const save = useUpsertRow('quran_segments');
  const [from, setFrom] = useState({ surah: 1, ayah: 1 });
  const [to, setTo] = useState({ surah: 1, ayah: 7 });
  const [rating, setRating] = useState('8');
  const [isNew, setIsNew] = useState(false);
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);
  const today = toISODate(new Date());

  const plan = useMemo(() => {
    const r = rating.trim() === '' ? NaN : Number(rating);
    return prepareAdd(QURAN_ROWS, segments, { fromSurah: from.surah, fromAyah: from.ayah, toSurah: to.surah, toAyah: to.ayah, rating: r, isNew, today });
  }, [segments, from, to, rating, isNew, today]);

  const onAdd = async () => {
    if (!plan.ok || plan.toAdd.length === 0) return;
    setBusy(true);
    try { for (const row of plan.toAdd) await save.mutateAsync(row); setMsg(s.added(plan.toAdd.length)); }
    finally { setBusy(false); }
  };
  const hint = !plan.ok ? (plan.reason === 'range' ? s.rangeInvalid : s.ratingInvalid) : plan.toAdd.length === 0 ? s.previewNone : s.preview(plan.toAdd.length, plan.skipped.length);
  return (
    <div className={`${cardClass} space-y-3 p-4`}>
      <h2 className="text-[15px] font-bold">{s.addTitle}</h2>
      <AyahSelect label={s.from} surah={from.surah} ayah={from.ayah} onSurah={(n) => { setMsg(''); setFrom({ ...from, surah: n }); }} onAyah={(n) => { setMsg(''); setFrom((f) => ({ ...f, ayah: n })); }} />
      <AyahSelect label={s.to} surah={to.surah} ayah={to.ayah} onSurah={(n) => { setMsg(''); setTo({ ...to, surah: n }); }} onAyah={(n) => { setMsg(''); setTo((t) => ({ ...t, ayah: n })); }} />
      <div className="flex flex-wrap items-end gap-4">
        <div className="w-40"><Input label={s.rating} type="number" dir="ltr" inputMode="numeric" min={0} max={10} value={rating} onChange={(e) => { setMsg(''); setRating(e.target.value); }} /></div>
        <label className="flex items-center gap-2 pb-2 text-sm"><input type="checkbox" checked={isNew} onChange={(e) => setIsNew(e.target.checked)} />{s.isNew}</label>
      </div>
      <div className="text-sm text-muted" role="status" data-testid="add-preview">{hint}</div>
      {save.error ? <ErrorNote error={save.error} /> : null}
      <div className="flex items-center gap-3">
        <Button className="min-h-11" disabled={busy || !plan.ok || plan.toAdd.length === 0} onClick={() => { void onAdd(); }}>{s.add}</Button>
        {msg && <span className="text-sm text-brand" role="status">{msg}</span>}
      </div>
    </div>
  );
}
