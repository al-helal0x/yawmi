// OWNER: Member 2 — the list of settings groups, each with a summary of its current values (navigation_ui.md §5).
import { Link } from 'react-router-dom';
import { ChevronLeft } from 'lucide-react';
import { Card, PageHeader, Spinner } from '@/shared/ui';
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
    <div className="space-y-4">
      <PageHeader title={strings.settingsTitle} />
      {isDemo && <p role="status" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">{strings.demoNotice}</p>}
      <LocationNoticeBox notice={location} />
      <Card>
        <ul className="divide-y divide-slate-100">
          {GROUP_IDS.map((id) => (
            <li key={id}>
              <Link to={`/settings/${id}`} className="flex min-h-11 items-center gap-3 py-3">
                <span className="min-w-0 flex-1">
                  <span className="block font-medium">{strings.groups.names[id]}</span>
                  <span className="block truncate text-xs text-muted">{groupSummary(id, settings, extra)}</span>
                </span>
                <ChevronLeft size={18} className="shrink-0 text-muted" aria-hidden />
              </Link>
            </li>
          ))}
        </ul>
      </Card>
    </div>
  );
}
