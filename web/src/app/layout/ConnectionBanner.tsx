// OWNER: Member 2 — neutral banner after two failures in a row, with «جرّب الآن» (contract §9, web part).
import { Link } from 'react-router-dom';
import { useQueryClient } from '@tanstack/react-query';
import { Button } from '@/shared/ui';
import { BANNER_AFTER } from '@/features/settings/sync/syncDiag';
import { useSyncStatus } from '@/features/settings/sync/useSyncStatus';
import { CONNECTION as C } from '@/features/settings/strings.field';
import { useConflicts } from '@/features/settings/SyncConflicts';
import { CONFLICTS } from '@/features/settings/strings.conflicts';

export default function ConnectionBanner() {
  const qc = useQueryClient();
  const { consecutive } = useSyncStatus();
  const conflicts = useConflicts().length;
  const failing = consecutive >= BANNER_AFTER;
  if (!failing && !conflicts) return null;
  return (
    <>
    {conflicts > 0 && (
      <div role="status" className="flex flex-wrap items-center gap-2 rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">
        <span className="flex-1">{CONFLICTS.banner(conflicts)}</span>
        <Link className="underline" to="/settings/data">{CONFLICTS.open}</Link>
      </div>
    )}
    {failing && (
    <div role="status" className="flex flex-wrap items-center gap-2 rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">
      <span className="flex-1">{C.banner}</span>
      <Button variant="ghost" className="!py-1 border border-amber-300" onClick={() => void qc.invalidateQueries()}>{C.tryNow}</Button>
    </div>
    )}
    </>
  );
}
