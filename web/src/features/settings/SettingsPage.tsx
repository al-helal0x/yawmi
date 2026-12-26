// OWNER: Member 2 — the list of settings groups, each with a summary of its current values (navigation_ui.md §5).
import { Link } from 'react-router-dom';
import { Spinner } from '@/shared/ui';
import { isDemo } from '@/shared/lib/env';
import { useAuth } from '@/features/auth/useAuth';
import { useUserSettings } from './useSettings';
import { useSyncStatus } from './sync/useSyncStatus';
import { GROUP_IDS, groupSummary, locationNotice } from './groups';
import LocationNoticeBox from './LocationNoticeBox';
import { CONNECTION } from './strings.field';
import { strings } from './strings';

export default function SettingsPage() {
  const { settings, row, isLoading } = useUserSettings();
  const { user } = useAuth();
  const sync = useSyncStatus();
  if (isLoading) return <Spinner />;

  const online = typeof navigator === 'undefined' || navigator.onLine !== false;
  const location = locationNotice(row, Intl.DateTimeFormat().resolvedOptions().timeZone, isDemo);
  const extra = {
    email: isDemo ? '' : user?.email ?? '',
    location,
    connection: !online ? CONNECTION.status.offline : sync.consecutive > 0 ? CONNECTION.status.trouble : CONNECTION.status.online,
  };

  return (
    <div className="space-y-2.5">
      <h1 className="text-[22px] font-bold">{strings.settingsTitle}</h1>
      {isDemo && <p role="status" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">{strings.demoNotice}</p>}
      <LocationNoticeBox notice={location} />
      <ul className="space-y-2.5">
        {GROUP_IDS.map((id) => (
          <li key={id}>
            <Link to={`/settings/${id}`} className="flex min-h-[78px] flex-col justify-center rounded-2xl bg-surface px-4 py-3 hover:bg-brand-light">
              <span className="text-base font-bold">{strings.groups.names[id]}</span>
              <span className="truncate text-[13px] text-muted">{groupSummary(id, settings, extra)}</span>
            </Link>
          </li>
        ))}
      </ul>
    </div>
  );
}
