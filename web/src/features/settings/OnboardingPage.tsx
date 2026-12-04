// OWNER: Member 2 — first-run wizard: name → location → prayer method/timezone → schedule.
import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Button, Card } from '@/shared/ui';
import { LocationFields, PrayerFields, ProfileFields, ScheduleFields, SleepFields } from './SettingsFields';
import { draftFromSettings, draftToPatch, validateSettings, type SettingsDraft, type SettingsErrors } from './settingsDraft';
import { useSaveSettings, useUserSettings } from './useSettings';
import { strings } from './strings';

const TOTAL = 5;
/** Which error keys block leaving each step. */
const STEP_KEYS: Record<number, (keyof SettingsErrors)[]> = {
  1: [], 2: ['latitude', 'longitude', 'location'], 3: ['timezone'], 4: ['bedtime_after_isha_min', 'safety_margin_pct'],
  5: ['target_bedtime', 'bedtime_tolerance_min', 'target_wake_time', 'wake_tolerance_min'],
};

export default function OnboardingPage() {
  const nav = useNavigate();
  const { settings, row, isLoading } = useUserSettings();
  const { save, isPending } = useSaveSettings();
  const [step, setStep] = useState(1);
  const [d, setD] = useState<SettingsDraft | null>(null);
  const [errors, setErrors] = useState<SettingsErrors>({});
  const [failed, setFailed] = useState(false);

  if (isLoading) return <div className="p-6 text-center text-muted">{strings.loading}</div>;
  const draft = d ?? draftFromSettings(settings, !!row);
  const set = (p: Partial<SettingsDraft>) => setD({ ...draft, ...p });

  const check = (): boolean => {
    const all = validateSettings(draft, { requireLocation: step >= 2 });
    const mine: SettingsErrors = {};
    for (const k of STEP_KEYS[step]) if (all[k]) mine[k] = all[k];
    setErrors(mine);
    return Object.keys(mine).length === 0;
  };

  const next = async () => {
    if (!check()) return;
    if (step < TOTAL) return setStep(step + 1);
    setFailed(false);
    const all = validateSettings(draft, { requireLocation: true });
    if (Object.keys(all).length) return setErrors(all);
    try { await save(draftToPatch(draft)); nav('/today', { replace: true }); } catch { setFailed(true); }
  };

  const props = { d: draft, set, errors };
  return (
    <div className="flex min-h-full items-center justify-center bg-canvas p-4">
      <Card className="w-full max-w-md">
        <h1 className="text-xl font-bold text-brand">{strings.onboardingTitle}</h1>
        {step === 1 && <p className="mt-1 text-sm text-muted">{strings.onboardingIntro}</p>}
        <div className="my-3 flex items-center gap-1" aria-hidden>
          {Array.from({ length: TOTAL }, (_, i) => <span key={i} className={`h-1.5 flex-1 rounded-full ${i < step ? 'bg-brand' : 'bg-slate-200'}`} />)}
        </div>
        <div className="mb-3 text-sm text-muted">{strings.step(step, TOTAL)} · {strings.steps[step - 1]}</div>

        {step === 1 && <ProfileFields {...props} />}
        {step === 2 && <LocationFields {...props} />}
        {step === 3 && <PrayerFields {...props} />}
        {step === 4 && <ScheduleFields {...props} />}
        {step === 5 && (<><p className="mb-3 text-sm text-muted">{strings.sleepOptional}</p><SleepFields {...props} /></>)}

        {failed && <p role="alert" className="mt-3 rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{strings.saveFailed}</p>}
        <div className="mt-5 flex justify-between gap-2">
          <Button variant="ghost" onClick={() => { setErrors({}); setStep(step - 1); }} disabled={step === 1}>{strings.back}</Button>
          <Button onClick={() => void next()} disabled={isPending}>{step === TOTAL ? (isPending ? strings.saving : strings.finish) : strings.next}</Button>
        </div>
      </Card>
    </div>
  );
}
