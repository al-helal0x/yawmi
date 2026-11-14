// OWNER: Member 2 — edit user_settings, export data (Edge Function `export-data`), sign out.
import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Download, LogOut } from 'lucide-react';
import { Button, Card, PageHeader, Spinner } from '@/shared/ui';
import { isDemo } from '@/shared/lib/env';
import { supabase } from '@/shared/lib/supabase';
import { useRows } from '@/shared/lib/useTable';
import { TABLES } from '@/shared/types/entities';
import { useAuth } from '@/features/auth/useAuth';
import { LocationFields, PrayerFields, ProfileFields, ScheduleFields } from './SettingsFields';
import { draftFromSettings, draftToPatch, exportFile, validateSettings, type SettingsDraft, type SettingsErrors } from './settingsDraft';
import { useSaveSettings, useUserSettings } from './useSettings';
import { strings } from './strings';

const S = strings;

function download(text: string, name: string) {
  const url = URL.createObjectURL(new Blob([text], { type: 'application/json;charset=utf-8' }));
  const a = document.createElement('a');
  a.href = url; a.download = name; document.body.appendChild(a); a.click(); a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

/** Demo mode has no server: export what is in memory (non-deleted rows of the 11 tables). */
function useDemoSnapshot() {
  const out: Record<string, unknown[]> = {};
  for (const t of TABLES) out[t] = useRows(t).data ?? []; // TABLES is a constant list → hook order is stable
  return out;
}

export default function SettingsPage() {
  const nav = useNavigate();
  const { settings, row, isLoading } = useUserSettings();
  const { save, isPending } = useSaveSettings();
  const { user, signOut } = useAuth();
  const demoTables = useDemoSnapshot();

  const [d, setD] = useState<SettingsDraft | null>(null);
  const [errors, setErrors] = useState<SettingsErrors>({});
  const [status, setStatus] = useState<'idle' | 'saved' | 'failed'>('idle');
  const [exp, setExp] = useState<'idle' | 'busy' | 'done' | 'failed'>('idle');

  if (isLoading) return <Spinner />;
  const draft = d ?? draftFromSettings(settings, !!row || isDemo);
  const set = (p: Partial<SettingsDraft>) => { setD({ ...draft, ...p }); setStatus('idle'); };

  const submit = async () => {
    const errs = validateSettings(draft, { requireLocation: !isDemo });
    setErrors(errs);
    if (Object.keys(errs).length) return;
    try { await save(draftToPatch(draft)); setStatus('saved'); } catch { setStatus('failed'); }
  };

  const doExport = async () => {
    setExp('busy');
    try {
      let payload: unknown;
      if (isDemo) payload = { exported_at: new Date().toISOString(), tables: demoTables };
      else {
        const { data, error } = await supabase.functions.invoke('export-data', { method: 'GET' });
        if (error) throw error;
        payload = typeof data === 'string' ? JSON.parse(data) : data;
      }
      const f = exportFile(payload);
      download(f.text, f.name);
      setExp('done');
    } catch { setExp('failed'); }
  };

  const logout = async () => { await signOut(); nav('/login', { replace: true }); };
  const props = { d: draft, set, errors };

  return (
    <div className="space-y-4">
      <PageHeader title={S.settingsTitle} />
      {isDemo && <p role="status" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">{S.demoNotice}</p>}

      <Card className="space-y-3"><h2 className="font-bold">{S.sections.profile}</h2><ProfileFields {...props} /></Card>
      <Card className="space-y-3"><h2 className="font-bold">{S.sections.location}</h2><LocationFields {...props} /></Card>
      <Card className="space-y-3"><h2 className="font-bold">{S.sections.prayer}</h2><PrayerFields {...props} /></Card>
      <Card className="space-y-3"><h2 className="font-bold">{S.sections.schedule}</h2><ScheduleFields {...props} /></Card>

      <div className="flex items-center gap-3">
        <Button onClick={() => void submit()} disabled={isPending}>{isPending ? S.saving : S.save}</Button>
        {status === 'saved' && <span role="status" className="text-sm text-brand">{S.saved}</span>}
        {status === 'failed' && <span role="alert" className="text-sm text-red-600">{S.saveFailed}</span>}
      </div>

      <Card className="space-y-2">
        <h2 className="font-bold">{S.data.exportTitle}</h2>
        <p className="text-sm text-muted">{S.data.exportHint}{isDemo ? ` ${S.data.demoExportNote}` : ''}</p>
        <div className="flex items-center gap-3">
          <Button variant="ghost" className="border border-brand/30" onClick={() => void doExport()} disabled={exp === 'busy'}>
            <Download size={16} className="me-1 inline" />{exp === 'busy' ? S.data.exporting : S.data.export}
          </Button>
          {exp === 'done' && <span role="status" className="text-sm text-brand">{S.data.exported}</span>}
          {exp === 'failed' && <span role="alert" className="text-sm text-red-600">{S.data.exportFailed}</span>}
        </div>
      </Card>

      <Card className="space-y-2">
        <h2 className="font-bold">{S.sections.account}</h2>
        <p className="text-sm text-muted">{isDemo ? S.account.demoUser : user?.email ? S.account.signedInAs(user.email) : ''}</p>
        {!isDemo && <Button variant="danger" onClick={() => void logout()}><LogOut size={16} className="me-1 inline" />{S.account.signOut}</Button>}
      </Card>
    </div>
  );
}
