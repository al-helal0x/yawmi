// OWNER: Member 2 — edit user_settings, export data (Edge Function `export-data`), sign out.
import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { LogOut } from 'lucide-react';
import { Button, Card, PageHeader, Spinner } from '@/shared/ui';
import { isDemo } from '@/shared/lib/env';
import { useAuth } from '@/features/auth/useAuth';
import { LocationFields, PrayerFields, ProfileFields, ScheduleFields, SleepFields } from './SettingsFields';
import { draftFromSettings, draftToPatch, validateSettings, type SettingsDraft, type SettingsErrors } from './settingsDraft';
import { useSaveSettings, useUserSettings } from './useSettings';
import BackupSection from './backup/BackupSection';
import PrayerSettingsSection from './PrayerSettingsSection';
import ConnectionSection from './ConnectionSection';
import FieldModeSection from './FieldModeSection';
import { PRAYER_UI } from './strings.prayer';
import { strings } from './strings';

const S = strings;

export default function SettingsPage() {
  const nav = useNavigate();
  const { settings, row, isLoading } = useUserSettings();
  const { save, isPending } = useSaveSettings();
  const { user, signOut } = useAuth();

  const [d, setD] = useState<SettingsDraft | null>(null);
  const [errors, setErrors] = useState<SettingsErrors>({});
  const [status, setStatus] = useState<'idle' | 'saved' | 'failed'>('idle');

  if (isLoading) return <Spinner />;
  const draft = d ?? draftFromSettings(settings, !!row || isDemo);
  const set = (p: Partial<SettingsDraft>) => { setD({ ...draft, ...p }); setStatus('idle'); };

  const submit = async () => {
    const errs = validateSettings(draft, { requireLocation: !isDemo });
    setErrors(errs);
    if (Object.keys(errs).length) return;
    try { await save(draftToPatch(draft)); setStatus('saved'); } catch { setStatus('failed'); }
  };

  const logout = async () => { await signOut(); nav('/login', { replace: true }); };
  const props = { d: draft, set, errors };

  return (
    <div className="space-y-4">
      <PageHeader title={S.settingsTitle} />
      {isDemo && <p role="status" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">{S.demoNotice}</p>}

      <Card className="space-y-3"><h2 className="font-bold">{S.sections.profile}</h2><ProfileFields {...props} /></Card>
      <Card className="space-y-3"><h2 className="font-bold">{S.sections.location}</h2><LocationFields {...props} /></Card>
      <Card className="space-y-3"><h2 className="font-bold">{PRAYER_UI.timesCardTitle}</h2><PrayerFields {...props} /></Card>
      <Card className="space-y-3"><h2 className="font-bold">{S.sections.schedule}</h2><ScheduleFields {...props} /></Card>
      <Card className="space-y-3"><h2 className="font-bold">{S.sections.sleep}</h2><SleepFields {...props} /></Card>

      <div className="flex items-center gap-3">
        <Button onClick={() => void submit()} disabled={isPending}>{isPending ? S.saving : S.save}</Button>
        {status === 'saved' && <span role="status" className="text-sm text-brand">{S.saved}</span>}
        {status === 'failed' && <span role="alert" className="text-sm text-red-600">{S.saveFailed}</span>}
      </div>

      <PrayerSettingsSection />

      <FieldModeSection />

      <BackupSection />

      <ConnectionSection />

      <Card className="space-y-2">
        <h2 className="font-bold">{S.sections.account}</h2>
        <p className="text-sm text-muted">{isDemo ? S.account.demoUser : user?.email ? S.account.signedInAs(user.email) : ''}</p>
        {!isDemo && <Button variant="danger" onClick={() => void logout()}><LogOut size={16} className="me-1 inline" />{S.account.signOut}</Button>}
      </Card>
    </div>
  );
}
