// OWNER: Member 2 — one settings group per page. «حفظ» writes and checks this page's fields only (navigation_ui.md §5).
import { useCallback, useEffect, useRef, useState } from 'react';
import { Link, Navigate, useBlocker, useNavigate, useParams } from 'react-router-dom';
import { ChevronRight, LogOut } from 'lucide-react';
import { Button, Card, Spinner } from '@/shared/ui';
import { isDemo } from '@/shared/lib/env';
import { useAuth } from '@/features/auth/useAuth';
import { LocationFields, PrayerFields, ProfileFields, ScheduleFields, SleepFields } from './SettingsFields';
import { draftFromSettings, type SettingsDraft, type SettingsErrors } from './settingsDraft';
import { useSaveSettingsPatch, useUserSettings } from './useSettings';
import { GROUP_FIELDS, groupDirty, groupErrors, groupPatch, isGroupId, locationNotice, type GroupId } from './groups';
import BackupSection from './backup/BackupSection';
import PrayerSettingsSection from './PrayerSettingsSection';
import ConnectionSection from './ConnectionSection';
import SyncConflicts from './SyncConflicts';
import FieldModeSection from './FieldModeSection';
import LocationNoticeBox from './LocationNoticeBox';
import UnsavedDialog from './UnsavedDialog';
import { strings } from './strings';

const S = strings;
const CARD = 'space-y-3 !rounded-2xl !border-0 !shadow-none';
const FIELDS = '[&_input:not([type=checkbox])]:min-h-12 [&_input:not([type=checkbox])]:rounded-xl [&_select]:min-h-12 [&_select]:rounded-xl';

export default function SettingsGroupPage() {
  const { group } = useParams();
  if (!isGroupId(group)) return <Navigate to="/settings" replace />;
  return <GroupForm key={group} group={group} />;
}

function GroupForm({ group }: { group: GroupId }) {
  const navigate = useNavigate();
  const { settings, row, isLoading } = useUserSettings();
  const { save, isPending } = useSaveSettingsPatch();
  const { user, signOut } = useAuth();
  const [d, setD] = useState<SettingsDraft | null>(null);
  const [errors, setErrors] = useState<SettingsErrors>({});
  const [status, setStatus] = useState<'idle' | 'saved' | 'failed'>('idle');
  const [prayerDirty, setPrayerDirty] = useState(false);
  const [askLogout, setAskLogout] = useState(false);
  const leaving = useRef(false);

  const saved = draftFromSettings(settings, !!row || isDemo);
  const draft = d ?? saved;
  const dirty = (d !== null && groupDirty(group, d, saved)) || prayerDirty;
  // Functional update: «حدد موقعي» calls `set` twice from one callback.
  const set = useCallback((p: Partial<SettingsDraft>) => {
    setD((prev) => ({ ...(prev ?? saved), ...p }));
    setStatus('idle');
  }, [saved]);

  const blocker = useBlocker(({ currentLocation, nextLocation }) => dirty && !leaving.current && currentLocation.pathname !== nextLocation.pathname);
  useEffect(() => {
    if (!dirty) return;
    const warn = (e: BeforeUnloadEvent) => { e.preventDefault(); e.returnValue = ''; };
    window.addEventListener('beforeunload', warn);
    return () => window.removeEventListener('beforeunload', warn);
  }, [dirty]);

  if (isLoading) return <Spinner />;

  const submit = async () => {
    const errs = groupErrors(group, draft, { requireLocation: !isDemo });
    setErrors(errs);
    if (Object.keys(errs).length) return;
    try { await save(groupPatch(group, draft)); setD(null); setStatus('saved'); } catch { setStatus('failed'); }
  };
  const logout = async () => { leaving.current = true; await signOut(); navigate('/login', { replace: true }); };
  const props = { d: draft, set, errors };

  return (
    <div className={`flex min-h-[calc(100dvh-8rem)] flex-col gap-3 md:min-h-0 ${FIELDS}`}>
      <div className="flex items-center gap-1">
        <Link to="/settings" aria-label={S.settingsTitle} className="-ms-3 flex h-11 w-11 items-center justify-center rounded-xl text-brand">
          <ChevronRight size={22} aria-hidden />
        </Link>
        <h1 className="text-[22px] font-bold">{S.groups.names[group]}</h1>
      </div>

      {group === 'account' && (
        <Card className={CARD}>
          <ProfileFields {...props} />
          <p className="text-sm text-muted">{isDemo ? S.account.demoUser : user?.email ? S.account.signedInAs(user.email) : ''}</p>
        </Card>
      )}

      {group === 'location' && (
        <>
          <LocationNoticeBox notice={locationNotice(row, Intl.DateTimeFormat().resolvedOptions().timeZone, isDemo)} />
          <LocationFields {...props} page><PrayerFields {...props} zoneFirst /></LocationFields>
          <details className="rounded-2xl bg-surface">
            <summary className="flex min-h-[68px] cursor-pointer list-none flex-col justify-center px-4 py-3">
              <span className="text-base font-bold">{S.prayerTimes}</span>
              <span className="text-[13px] text-muted">{S.prayerTimesHint}</span>
            </summary>
            <div className="[&>div]:!border-0 [&>div]:!shadow-none"><PrayerSettingsSection onDirtyChange={setPrayerDirty} /></div>
          </details>
        </>
      )}

      {group === 'day' && (
        <>
          <Card className={CARD}><h2 className="font-bold">{S.sections.schedule}</h2><ScheduleFields {...props} /></Card>
          <Card className={CARD}><h2 className="font-bold">{S.sections.sleep}</h2><SleepFields {...props} /></Card>
        </>
      )}

      {group === 'reminders' && <FieldModeSection />}

      {group === 'data' && (<><SyncConflicts /><ConnectionSection /><BackupSection /></>)}

      {GROUP_FIELDS[group] && (
        <div className="mt-auto space-y-1">
          <div className="flex flex-wrap items-center gap-3">
            <Button className="min-h-[52px] w-full !text-base !font-bold" onClick={() => void submit()} disabled={isPending}>{isPending ? S.saving : S.save}</Button>
            {status === 'saved' && <span role="status" className="text-sm text-brand">{S.saved}</span>}
            {status === 'failed' && <span role="alert" className="text-sm text-red-600">{S.saveFailed}</span>}
          </div>
          {group === 'location' && <p className="text-xs text-muted">{S.locationSaveHint}</p>}
        </div>
      )}

      {group === 'account' && !isDemo && (
        <Button variant="danger" className="min-h-11" onClick={() => (dirty ? setAskLogout(true) : void logout())}>
          <LogOut size={16} className="me-1 inline" />{S.account.signOut}
        </Button>
      )}

      {(blocker.state === 'blocked' || askLogout) && (
        <UnsavedDialog
          onStay={() => { setAskLogout(false); blocker.reset?.(); }}
          onLeave={() => { if (askLogout) { setAskLogout(false); void logout(); } else blocker.proceed?.(); }}
        />
      )}
    </div>
  );
}
