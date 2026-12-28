// OWNER: Manager — contracts/sync_v2.md §4: both values of every differing field, two buttons, no default choice.
import { useState, useSyncExternalStore } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { Button, Card } from '@/shared/ui';
import { writer } from '@/shared/lib/useTable';
import { same } from '@/shared/lib/syncV2';
import type { Pending } from '@/shared/lib/rowWriter';
import { useAuth } from '@/features/auth/useAuth';
import { CONFLICTS as C } from './strings.conflicts';

/** Conflicts of the signed-in account only (the browser may be shared). */
export function useConflicts(): Pending[] {
  const all = useSyncExternalStore(writer.subscribe, writer.conflicts);
  const { session } = useAuth();
  return all.filter((c) => !c.userId || c.userId === session?.user.id);
}

export const differing = (c: Pending) =>
  Object.keys(c.data).filter((k) => k !== 'id' && !same(c.data[k], c.conflict?.[k]) && !(k === 'deleted_at' && !!c.data[k] === !!c.conflict?.[k]));

const show = (field: string, v: unknown) => {
  if (field === 'deleted_at') return v ? C.deleted : C.present;
  if (v === null || v === undefined || v === '') return C.empty;
  return typeof v === 'object' ? JSON.stringify(v) : String(v);
};
const titleOf = (c: Pending) => String(c.conflict?.title ?? c.conflict?.name ?? c.conflict?.entry_date ?? c.conflict?.date ?? '');

function Conflict({ c }: { c: Pending }) {
  const qc = useQueryClient();
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);
  const choose = async (choice: 'mine' | 'theirs') => {
    setBusy(true); setFailed(false);
    try { await writer.resolveConflict(c.table, c.id, choice); await qc.invalidateQueries({ queryKey: [c.table] }); }
    catch { setFailed(true); }
    finally { setBusy(false); }
  };
  const updated = c.conflict?.updated_at;
  return (
    <li className="space-y-2 border-t border-brand/15 pt-3">
      <div className="font-medium">{C.tables[c.table] ?? c.table}{titleOf(c) && `: ${titleOf(c)}`}</div>
      <dl className="space-y-2 text-sm">
        {differing(c).map((k) => (
          <div key={k}>
            <dt className="text-muted">{C.fields[k] ?? <bdi dir="ltr">{k}</bdi>}</dt>
            <dd className="break-words">{C.mine}: <bdi>{show(k, c.data[k])}</bdi></dd>
            <dd className="break-words">{C.theirs}: <bdi>{show(k, c.conflict?.[k])}</bdi></dd>
          </div>
        ))}
      </dl>
      {typeof updated === 'string' && <div className="text-xs text-muted">{C.savedAt(new Date(updated).toLocaleString('ar-u-nu-latn', { dateStyle: 'short', timeStyle: 'short' }))}</div>}
      <div className="flex gap-2">
        <Button variant="ghost" className="border border-brand/30" disabled={busy} onClick={() => void choose('mine')}>{C.mine}</Button>
        <Button variant="ghost" className="border border-brand/30" disabled={busy} onClick={() => void choose('theirs')}>{C.theirs}</Button>
      </div>
      {failed && <p role="alert" className="text-sm">{C.failed}</p>}
    </li>
  );
}

export default function SyncConflicts() {
  const conflicts = useConflicts();
  if (conflicts.length === 0) return null;
  return (
    <Card className="space-y-3">
      <h2 className="font-bold">{C.title}</h2>
      <p className="text-sm text-muted">{C.hint}</p>
      <ul className="space-y-3">{conflicts.map((c) => <Conflict key={`${c.table}:${c.id}`} c={c} />)}</ul>
    </Card>
  );
}
