// Member 3 (phase 4, round G) — «محفوظي» (/quran): activation + settings, adding memorized ranges, and the list. Numbers and surah names only.
import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { Button, Card, EmptyState, Input, PageHeader, Spinner } from '@/shared/ui';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { toISODate } from '@/shared/lib/time';
import { QURAN_ROWS, SURAH_NAMES } from '@/shared/quran/data';
import { useSaveSettings, useUserSettings } from '../../settings/useSettings';
import { Chip, ErrorNote, Select } from '../../ideas/ui';
import { groupBySurah, prepareAdd, ratingOf, surahLengths } from './addMemorized';
import { DISABLE_VALUE, LIMITS, NUMERIC_KEYS, effectiveSettings, enableValue, formOf, isEnabled, mergeSettings, type NumericKey, type SettingsForm } from './settings';
import { strings as s } from './strings';

const LENGTHS = surahLengths(QURAN_ROWS);
const LABEL: Record<NumericKey, string> = { near_min: s.nearMin, far_min: s.farMin, sec_per_page: s.secPerPage };

export default function QuranLibraryPage() {
  const { settings, isLoading } = useUserSettings();
  const enabled = isEnabled(settings.quran);
  if (isLoading) return <Spinner />;
  return (
    <div className="mx-auto max-w-3xl space-y-4">
      <PageHeader title={s.title} actions={enabled ? <Link to="/quran/today" className="rounded-lg bg-brand px-3 py-1.5 text-sm text-white">{s.todayLink}</Link> : undefined} />
      {enabled ? (<><SettingsCard /><AddCard /><LibraryList /></>) : <OffCard />}
    </div>
  );
}

function OffCard() {
  const { save, isPending, error } = useSaveSettings();
  return (
    <Card className="space-y-3 p-4">
      <h2 className="font-medium">{s.offTitle}</h2>
      <p className="text-sm text-muted">{s.offBody}</p>
      <ErrorNote error={error} />
      <Button disabled={isPending} onClick={() => { void save({ quran: enableValue() }); }}>{s.enable}</Button>
    </Card>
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
    <Card className="space-y-3 p-4">
      <h2 className="font-medium">{s.settingsTitle}</h2>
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
        <Button disabled={isPending} onClick={() => { void onSave(); }}>{s.save}</Button>
        {done && <span className="text-sm text-brand" role="status">{s.saved}</span>}
        <span className="grow" />
        <Button variant="ghost" disabled={isPending} onClick={() => { void save({ quran: DISABLE_VALUE }); }}>{s.disable}</Button>
      </div>
      <p className="text-xs text-muted">{s.disableNote}</p>
    </Card>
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
    <Card className="space-y-3 p-4">
      <h2 className="font-medium">{s.addTitle}</h2>
      <AyahSelect label={s.from} surah={from.surah} ayah={from.ayah} onSurah={(n) => { setMsg(''); setFrom({ ...from, surah: n }); }} onAyah={(n) => { setMsg(''); setFrom((f) => ({ ...f, ayah: n })); }} />
      <AyahSelect label={s.to} surah={to.surah} ayah={to.ayah} onSurah={(n) => { setMsg(''); setTo({ ...to, surah: n }); }} onAyah={(n) => { setMsg(''); setTo((t) => ({ ...t, ayah: n })); }} />
      <div className="flex flex-wrap items-end gap-4">
        <div className="w-40"><Input label={s.rating} type="number" dir="ltr" inputMode="numeric" min={0} max={10} value={rating} onChange={(e) => { setMsg(''); setRating(e.target.value); }} /></div>
        <label className="flex items-center gap-2 pb-2 text-sm"><input type="checkbox" checked={isNew} onChange={(e) => setIsNew(e.target.checked)} />{s.isNew}</label>
      </div>
      <div className="text-sm text-muted" role="status" data-testid="add-preview">{hint}</div>
      {save.error ? <ErrorNote error={save.error} /> : null}
      <div className="flex items-center gap-3">
        <Button disabled={busy || !plan.ok || plan.toAdd.length === 0} onClick={() => { void onAdd(); }}>{s.add}</Button>
        {msg && <span className="text-sm text-brand" role="status">{msg}</span>}
      </div>
    </Card>
  );
}

function LibraryList() {
  const { data: segments = [], isLoading } = useRows('quran_segments');
  const del = useSoftDelete('quran_segments');
  const groups = useMemo(() => groupBySurah(segments), [segments]);
  return (
    <Card className="space-y-3 p-4">
      <h2 className="font-medium">{s.listTitle}</h2>
      {isLoading ? <Spinner /> : groups.length === 0 ? <EmptyState title={s.empty} hint={s.emptyHint} /> : groups.map((g) => (
        <section key={g.surah} className="space-y-1" data-testid="surah-group">
          <h3 className="text-sm font-medium text-brand">{SURAH_NAMES[g.surah - 1]} <span className="text-xs font-normal text-muted">({s.count(g.segments.length)})</span></h3>
          <ul className="divide-y divide-slate-100">
            {g.segments.map((m) => (
              <li key={m.id} className="flex items-center justify-between gap-2 py-1.5 text-sm">
                <span>{s.segAyat(m.ayah_from, m.ayah_to)} · {s.segPage(m.page)} · {s.halves(m.halves)} · {s.segRating(ratingOf(m.rating10))}{m.is_new && <span className="mr-2 rounded-full bg-slate-100 px-2 py-0.5 text-xs text-muted">{s.newBadge}</span>}</span>
                <button type="button" className="text-xs text-red-600 hover:underline" onClick={() => { if (window.confirm(s.confirmDelete)) del.mutate(m.id); }}>{s.del}</button>
              </li>
            ))}
          </ul>
        </section>
      ))}
    </Card>
  );
}
