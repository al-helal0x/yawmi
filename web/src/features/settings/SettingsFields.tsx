// OWNER: Member 2 — field groups shared by SettingsPage (all at once) and OnboardingPage (one group per step).
import { useState } from 'react';
import { LocateFixed } from 'lucide-react';
import { Button, Input } from '@/shared/ui';
import { Field, Select } from '@/features/schedule/formControls';
import type { SettingsDraft, SettingsErrors } from './settingsDraft';
import { PRAYER_METHODS, WEEK_START_OPTIONS, strings } from './strings';

interface P { d: SettingsDraft; set: (p: Partial<SettingsDraft>) => void; errors: SettingsErrors }
const F = strings.fields;

export function ProfileFields({ d, set }: P) {
  return <Input label={F.displayName} placeholder={F.displayNameHint} value={d.display_name} onChange={(e) => set({ display_name: e.target.value })} />;
}

export function LocationFields({ d, set, errors }: P) {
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

  return (
    <div className="space-y-3">
      <Button type="button" variant="ghost" className="border border-brand/30" onClick={locate} disabled={busy}>
        <LocateFixed size={16} className="me-1 inline" />{busy ? F.locating : F.locate}
      </Button>
      {msg && <p role="alert" className="rounded-lg bg-amber-50 px-3 py-2 text-sm text-amber-800">{msg}</p>}
      <Input label={F.city} value={d.city} onChange={(e) => set({ city: e.target.value })} />
      <div className="grid grid-cols-2 gap-2">
        <Field label={F.latitude} error={errors.latitude}><Input type="number" step="any" dir="ltr" inputMode="decimal" value={d.latitude} onChange={(e) => set({ latitude: e.target.value })} /></Field>
        <Field label={F.longitude} error={errors.longitude}><Input type="number" step="any" dir="ltr" inputMode="decimal" value={d.longitude} onChange={(e) => set({ longitude: e.target.value })} /></Field>
      </div>
      {errors.location && <p role="alert" className="text-xs text-red-600">{errors.location}</p>}
      <p className="text-xs text-muted">{F.locationHint}</p>
    </div>
  );
}

export function PrayerFields({ d, set, errors }: P) {
  return (
    <div className="space-y-3">
      <Field label={F.prayerMethod}>
        <Select value={d.prayer_method} onChange={(e) => set({ prayer_method: Number(e.target.value) })}>
          {PRAYER_METHODS.map((m) => <option key={m.value} value={m.value}>{m.label}</option>)}
          {!PRAYER_METHODS.some((m) => m.value === d.prayer_method) && <option value={d.prayer_method}>#{d.prayer_method}</option>}
        </Select>
      </Field>
      <Field label={F.timezone} hint={F.timezoneHint} error={errors.timezone}>
        <Input dir="ltr" value={d.timezone} onChange={(e) => set({ timezone: e.target.value })} />
      </Field>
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

export function SleepFields({ d, set, errors }: P) {
  return (
    <div className="space-y-3">
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        <TimeField label={F.targetBedtime} hint={F.targetBedtimeHint} value={d.target_bedtime} error={errors.target_bedtime} onChange={(v) => set({ target_bedtime: v })} />
        <Field label={F.bedtimeTolerance} hint={F.toleranceHint} error={errors.bedtime_tolerance_min}>
          <Input type="number" inputMode="numeric" min={5} max={180} dir="ltr" value={d.bedtime_tolerance_min} onChange={(e) => set({ bedtime_tolerance_min: e.target.value })} />
        </Field>
        <TimeField label={F.targetWake} value={d.target_wake_time} error={errors.target_wake_time} onChange={(v) => set({ target_wake_time: v })} />
        <Field label={F.wakeTolerance} hint={F.toleranceHint} error={errors.wake_tolerance_min}>
          <Input type="number" inputMode="numeric" min={5} max={180} dir="ltr" value={d.wake_tolerance_min} onChange={(e) => set({ wake_tolerance_min: e.target.value })} />
        </Field>
      </div>
    </div>
  );
}
