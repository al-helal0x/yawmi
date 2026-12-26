// OWNER: Member 2 — field groups shared by SettingsPage (all at once) and OnboardingPage (one group per step).
import { useState } from 'react';
import { LocateFixed } from 'lucide-react';
import { Button, Input } from '@/shared/ui';
import { Field, Select } from '@/features/schedule/formControls';
import { PrayerNameLabelAr, PrayerNameValues } from '@/shared/types/enums';
import type { SettingsDraft, SettingsErrors } from './settingsDraft';
import { PRAYER_METHODS, WEEK_START_OPTIONS, strings } from './strings';

interface P { d: SettingsDraft; set: (p: Partial<SettingsDraft>) => void; errors: SettingsErrors }
const F = strings.fields;

export function ProfileFields({ d, set }: P) {
  return <Input label={F.displayName} placeholder={F.displayNameHint} value={d.display_name} onChange={(e) => set({ display_name: e.target.value })} />;
}

export function LocationFields({ d, set, errors, page, children }: P & { page?: boolean; children?: React.ReactNode }) {
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState<string | null>(null);

  const locate = () => {
    setMsg(null);
    if (!('geolocation' in navigator)) return setMsg(strings.geo.unsupported);
    setBusy(true);
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        setBusy(false);
        set({ latitude: pos.coords.latitude.toFixed(4), longitude: pos.coords.longitude.toFixed(4) });
        try { set({ timezone: Intl.DateTimeFormat().resolvedOptions().timeZone || d.timezone }); } catch { /* keep current */ }
      },
      (err) => { setBusy(false); setMsg(err.code === err.PERMISSION_DENIED ? strings.geo.denied : strings.geo.failed); },
      { enableHighAccuracy: false, timeout: 15_000, maximumAge: 10 * 60_000 },
    );
  };

  const city = <Input label={F.city} value={d.city} onChange={(e) => set({ city: e.target.value })} />;
  const button = (
    <>
      <Button type="button" variant="ghost" className={`border ${page ? 'min-h-12 w-full border-brand text-base' : 'border-brand/30'}`} onClick={locate} disabled={busy}>
        {!page && <LocateFixed size={16} className="me-1 inline" />}{busy ? F.locating : F.locate}
      </Button>
      {msg && <p role="alert" className="rounded-lg bg-amber-50 px-3 py-2 text-sm text-amber-800">{msg}</p>}
    </>
  );
  const coords = (
    <div className="space-y-2">
      <div className="grid grid-cols-2 gap-2">
        <Field label={F.latitude} error={errors.latitude}><Input type="number" step="any" dir="ltr" inputMode="decimal" value={d.latitude} onChange={(e) => set({ latitude: e.target.value })} /></Field>
        <Field label={F.longitude} error={errors.longitude}><Input type="number" step="any" dir="ltr" inputMode="decimal" value={d.longitude} onChange={(e) => set({ longitude: e.target.value })} /></Field>
      </div>
      {errors.location && <p role="alert" className="text-xs text-red-600">{errors.location}</p>}
      <p className="text-xs text-muted">{F.locationHint}</p>
    </div>
  );

  if (!page) return <div className="space-y-3">{button}{city}{coords}</div>;
  return (
    <div className="space-y-3">
      {city}
      {children}
      {button}
      <details open={!!(errors.latitude || errors.longitude || errors.location) || undefined}>
        <summary className="flex min-h-11 cursor-pointer items-center text-[13px] text-muted">{strings.coordinates}</summary>
        {coords}
      </details>
    </div>
  );
}

export function PrayerFields({ d, set, errors, zoneFirst }: P & { zoneFirst?: boolean }) {
  const zone = (
    <Field label={F.timezone} hint={F.timezoneHint} error={errors.timezone}>
      <Input dir="ltr" value={d.timezone} onChange={(e) => set({ timezone: e.target.value })} />
    </Field>
  );
  return (
    <div className="space-y-3">
      {zoneFirst && zone}
      <Field label={F.prayerMethod}>
        <Select value={d.prayer_method} onChange={(e) => set({ prayer_method: Number(e.target.value) })}>
          {PRAYER_METHODS.map((m) => <option key={m.value} value={m.value}>{m.label}</option>)}
          {!PRAYER_METHODS.some((m) => m.value === d.prayer_method) && <option value={d.prayer_method}>#{d.prayer_method}</option>}
        </Select>
      </Field>
      {!zoneFirst && zone}
    </div>
  );
}

export function ScheduleFields({ d, set, errors }: P) {
  return (
    <div className="space-y-3">
      <Field label={F.weekStart}>
        <Select value={d.week_start_day} onChange={(e) => set({ week_start_day: Number(e.target.value) })}>
          {WEEK_START_OPTIONS.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
        </Select>
      </Field>
      <Field label={F.bedtime} hint={F.bedtimeHint} error={errors.bedtime_after_isha_min}>
        <Input type="number" inputMode="numeric" min={0} max={300} dir="ltr" value={d.bedtime_after_isha_min} onChange={(e) => set({ bedtime_after_isha_min: e.target.value })} />
      </Field>
      <Field label={F.safetyMargin} hint={F.safetyMarginHint} error={errors.safety_margin_pct}>
        <Input type="number" inputMode="numeric" min={0} max={90} dir="ltr" value={d.safety_margin_pct} onChange={(e) => set({ safety_margin_pct: e.target.value })} />
      </Field>
      <Field label={F.tripMargin} hint={F.tripMarginHint} error={errors.trip_margin_min}>
        <Input type="number" inputMode="numeric" min={0} max={60} dir="ltr" value={d.trip_margin_min} onChange={(e) => set({ trip_margin_min: e.target.value })} />
      </Field>
    </div>
  );
}

function TimeField({ label, hint, value, error, onChange }: { label: string; hint?: string; value: string; error?: string; onChange: (v: string) => void }) {
  return (
    <Field label={label} hint={hint} error={error}>
      <div className="flex items-center gap-2">
        <Input type="time" dir="ltr" value={value} onChange={(e) => onChange(e.target.value)} />
        {value && <button type="button" className="shrink-0 text-xs text-brand hover:underline" onClick={() => onChange('')}>{F.clearTime}</button>}
      </div>
    </Field>
  );
}

/** Fixed time OR «prayer + offset» (rule S). `k` picks the bedtime or the wake fields of the draft. */
function AnchorOrFixed({ k, d, set, errors, fixedLabel, fixedHint, anchoredHint }: P & {
  k: 'bedtime' | 'wake'; fixedLabel: string; fixedHint?: string; anchoredHint: string;
}) {
  const key = (x: string) => `${k}_${x}` as keyof SettingsDraft;
  const fixedKey = k === 'bedtime' ? 'target_bedtime' : 'target_wake_time';
  const anchored = d[key('anchored')] as boolean;
  const patch = (p: Record<string, unknown>) => set(p as Partial<SettingsDraft>);
  return (
    <div className="space-y-2">
      <Field label={`${fixedLabel} — ${F.anchorMode}`}>
        <Select value={anchored ? 'prayer' : 'fixed'} onChange={(e) => patch({ [key('anchored')]: e.target.value === 'prayer' })}>
          <option value="fixed">{F.modeFixed}</option>
          <option value="prayer">{F.modePrayer}</option>
        </Select>
      </Field>
      {!anchored ? (
        <TimeField label={fixedLabel} hint={fixedHint} value={d[fixedKey]} error={errors[fixedKey]} onChange={(v) => patch({ [fixedKey]: v })} />
      ) : (
        <div className="space-y-2">
          <div className="grid grid-cols-3 gap-2">
            <Field label={F.prayer}>
              <Select value={d[key('prayer')] as string} onChange={(e) => patch({ [key('prayer')]: e.target.value })}>
                {PrayerNameValues.map((p) => <option key={p} value={p}>{PrayerNameLabelAr[p]}</option>)}
              </Select>
            </Field>
            <Field label={F.offsetDir}>
              <Select value={d[key('dir')] as string} onChange={(e) => patch({ [key('dir')]: e.target.value })}>
                <option value="after">{F.after}</option>
                <option value="before">{F.before}</option>
              </Select>
            </Field>
            <Field label={F.offsetMin} error={errors[key('offset') as 'bedtime_offset']}>
              <Input type="number" inputMode="numeric" min={0} max={720} dir="ltr" value={d[key('offset')] as string} onChange={(e) => patch({ [key('offset')]: e.target.value })} />
            </Field>
          </div>
          <p className="text-xs text-muted">{anchoredHint}</p>
        </div>
      )}
    </div>
  );
}

export function SleepFields({ d, set, errors }: P) {
  return (
    <div className="space-y-3">
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <AnchorOrFixed k="bedtime" d={d} set={set} errors={errors} fixedLabel={F.targetBedtime} fixedHint={F.targetBedtimeHint} anchoredHint={F.anchoredBedtimeHint} />
        <Field label={F.bedtimeTolerance} hint={F.toleranceHint} error={errors.bedtime_tolerance_min}>
          <Input type="number" inputMode="numeric" min={5} max={180} dir="ltr" value={d.bedtime_tolerance_min} onChange={(e) => set({ bedtime_tolerance_min: e.target.value })} />
        </Field>
        <AnchorOrFixed k="wake" d={d} set={set} errors={errors} fixedLabel={F.targetWake} anchoredHint={F.anchoredWakeHint} />
        <Field label={F.wakeTolerance} hint={F.toleranceHint} error={errors.wake_tolerance_min}>
          <Input type="number" inputMode="numeric" min={5} max={180} dir="ltr" value={d.wake_tolerance_min} onChange={(e) => set({ wake_tolerance_min: e.target.value })} />
        </Field>
      </div>
    </div>
  );
}
