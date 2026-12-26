// OWNER: Member 2 — the «الصلاة» section of the settings screen (contract §8.2). Logic: prayerSettingsDraft.ts.
import { useEffect, useState } from 'react';
import { Button, Card, Input } from '@/shared/ui';
import { PRAYERS, type PrayerSettings, type PrayerVenue } from '@/shared/constants/phase4';
import { Field, Select, Toggle } from '@/features/schedule/formControls';
import { WEEKDAY_AR } from '@/features/schedule/format';
import {
  addOverride, BOUNDS, draftFromStored, draftToStored, overridesComplete, parseBounded, patchOverride, removeOverride,
  setEnabled, setIqama, setJumuah, setVenueTime, switchValue, TIME_FIELDS, toggleDay, togglePrayer, VENUES, type Bounds,
} from './prayerSettingsDraft';
import { useSavePrayerSettings, useUserSettings } from './useSettings';
import { PRAYER_UI as S } from './strings.prayer';

/** Commits on blur / Enter, so a half-typed number is never judged. */
function NumberField({ label, value, bounds, onCommit }: { label: string; value: number; bounds: Bounds; onCommit: (n: number) => void }) {
  const [text, setText] = useState<string | null>(null);
  const [hint, setHint] = useState<string | null>(null);
  const commit = () => {
    if (text === null) return;
    const r = parseBounded(text, bounds, value);
    setText(null);
    setHint(r.hint);
    if (r.value !== value) onCommit(r.value);
  };
  return (
    <Field label={label}>
      <Input inputMode="numeric" dir="ltr" value={text ?? String(value)} onChange={(e) => setText(e.target.value)} onBlur={commit}
        onKeyDown={(e) => { if (e.key === 'Enter') commit(); }} />
      {/* Always one line high: a hint appearing on blur must not move the button being clicked. */}
      <span role="status" className="mt-1 block min-h-8 text-xs text-muted">{hint}</span>
    </Field>
  );
}

function Group({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <fieldset className="space-y-2 rounded-xl border border-slate-100 p-3">
      <legend className="px-1 text-sm font-medium">{title}</legend>
      {children}
    </fieldset>
  );
}

export default function PrayerSettingsSection({ onDirtyChange }: { onDirtyChange?: (dirty: boolean) => void } = {}) {
  const { settings } = useUserSettings();
  const { save, isPending } = useSavePrayerSettings();
  const stored = settings.prayer_settings;
  const [edit, setEdit] = useState<PrayerSettings | null>(null);
  const [askOff, setAskOff] = useState(false);
  const [status, setStatus] = useState<'idle' | 'saved' | 'retry' | 'incomplete'>('idle');
  const on = !!stored;
  const d = edit ?? draftFromStored(stored);
  const dirty = edit !== null && JSON.stringify(edit) !== JSON.stringify(draftFromStored(stored));
  useEffect(() => { onDirtyChange?.(dirty); }, [dirty, onDirtyChange]);
  const change = (f: (x: PrayerSettings) => PrayerSettings) => { setEdit((x) => f(x ?? draftFromStored(stored))); setStatus('idle'); };

  const write = async (value: Record<string, unknown> | null) => {
    try { await save(value); setEdit(null); setAskOff(false); setStatus('saved'); } catch { setStatus('retry'); }
  };

  return (
    <Card className="space-y-3">
      <h2 className="font-bold">{S.title}</h2>
      <Toggle label={S.enable} checked={on} onChange={(v) => {
        if (isPending) return;
        setStatus('idle');
        if (!v) setAskOff(true);
        else if (on) setAskOff(false);
        else void write(switchValue(true));
      }} />
      {on && askOff && (
        <div role="note" className="flex flex-wrap items-center gap-2 rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">
          <span className="flex-1">{S.offNote}</span>
          <Button variant="danger" disabled={isPending} onClick={() => void write(switchValue(false))}>{S.offConfirm}</Button>
          <Button variant="ghost" onClick={() => setAskOff(false)}>{S.cancel}</Button>
        </div>
      )}

      {on && (
        <>
          <h3 className="text-sm font-bold">{S.venuesTitle}</h3>
          {VENUES.map((v) => (
            <Group key={v} title={S.venue[v]}>
              <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
                {TIME_FIELDS.map((f) => (
                  <NumberField key={f} label={S.field[f]} value={d.venues[v][f]} bounds={BOUNDS[f]} onCommit={(n) => change((x) => setVenueTime(x, v, f, n))} />
                ))}
              </div>
            </Group>
          ))}

          <Group title={S.perPrayerTitle}>
            {PRAYERS.map((p) => (
              <div key={p} className="grid grid-cols-[5rem_1fr_auto] items-center gap-3">
                <span className="text-sm">{S.prayer[p]}</span>
                <NumberField label={S.iqama} value={d.iqama_offset_min[p]} bounds={BOUNDS.iqama_offset_min} onCommit={(n) => change((x) => setIqama(x, p, n))} />
                <Toggle label={S.enabled} checked={d.enabled[p]} onChange={(c) => change((x) => setEnabled(x, p, c))} />
              </div>
            ))}
          </Group>

          <Group title={S.jumuahTitle}>
            <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
              {TIME_FIELDS.map((f) => (
                <NumberField key={f} label={S.field[f]} value={d.jumuah[f]} bounds={f === 'prayer_min' ? BOUNDS.jumuah_prayer_min : BOUNDS[f]}
                  onCommit={(n) => change((x) => setJumuah(x, f, n))} />
              ))}
            </div>
            <NumberField label={S.iqama} value={d.jumuah.iqama_offset_min} bounds={BOUNDS.iqama_offset_min} onCommit={(n) => change((x) => setJumuah(x, 'iqama_offset_min', n))} />
          </Group>

          <Group title={S.overridesTitle}>
            <p className="text-xs text-muted">{S.overridesHint}</p>
            {d.venue_overrides.map((o, i) => (
              <div key={i} className="space-y-2 rounded-xl bg-canvas p-2">
                <div role="group" aria-label={S.days} className="flex flex-wrap gap-3">
                  {[1, 2, 3, 4, 5, 6, 7].map((day) => (
                    <Toggle key={day} label={WEEKDAY_AR[day]} checked={o.days.includes(day)} onChange={() => change((x) => patchOverride(x, i, { days: toggleDay(x.venue_overrides[i].days, day) }))} />
                  ))}
                </div>
                <div role="group" aria-label={S.prayers} className="flex flex-wrap gap-3">
                  {PRAYERS.map((p) => (
                    <Toggle key={p} label={S.prayer[p]} checked={o.prayers.includes(p)} onChange={() => change((x) => patchOverride(x, i, { prayers: togglePrayer(x.venue_overrides[i].prayers, p) }))} />
                  ))}
                </div>
                <div className="flex items-end gap-2">
                  <Field label={S.place}>
                    <Select value={o.venue} onChange={(e) => change((x) => patchOverride(x, i, { venue: e.target.value as PrayerVenue }))}>
                      {VENUES.map((v) => <option key={v} value={v}>{S.venue[v]}</option>)}
                    </Select>
                  </Field>
                  <Button variant="ghost" onClick={() => change((x) => removeOverride(x, i))}>{S.remove}</Button>
                </div>
              </div>
            ))}
            <Button variant="ghost" className="border border-brand/30" onClick={() => change(addOverride)}>{S.add}</Button>
          </Group>

          <Button disabled={isPending} onClick={() => (overridesComplete(d) ? void write(draftToStored(d)) : setStatus('incomplete'))}>
            {isPending ? S.saving : S.save}
          </Button>
        </>
      )}
      {/* Fixed height: removing this line on blur must not move the button being clicked (scroll clamping). */}
      <p role="status" className={`min-h-5 text-sm ${status === 'saved' ? 'text-brand' : 'text-muted'}`}>
        {status === 'saved' ? S.saved : status === 'retry' ? S.retry : status === 'incomplete' ? S.incomplete : ''}
      </p>
    </Card>
  );
}
