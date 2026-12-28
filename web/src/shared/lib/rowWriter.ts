// OWNER: Manager — every row write of the web goes through here (contracts/sync_v2.md).
// The web keeps no local database: what survives a reload is, per row, the write ids that were never
// acknowledged and an unresolved conflict («mine» + the newer row of the server).
import { onPull, same, type Row, type SyncState } from './syncV2';

export interface Pending { table: string; id: string; userId: string | null; data: Row; sent: string[]; conflict: Row | null }
export interface Server {
  upsert(table: string, row: Row): Promise<Row>;
  update(table: string, id: string, patch: Row): Promise<Row>;
  get(table: string, id: string): Promise<Row | null>;
}
/** Captured when the person saves, not when the request leaves (an offline write is sent later). */
export interface Intent { table: string; id: string; patch: Row; base: number | null; writeId: string; mode: 'upsert' | 'update'; overwrite?: boolean }

const KEY = 'yawmi.sync.v2';
export const isConflict = (e: unknown) => {
  const x = e as { code?: unknown; message?: unknown } | null;
  return x?.code === 'PT409' || String(x?.message ?? '').includes('sync_conflict');
};
const strip = ({ rev: _r, base_rev: _b, write_id: _w, ...row }: Row): Row => row;

/** Every field I changed already has my value on the server (two deletions agree whatever their time). */
const alreadyThere = (patch: Row, remote: Row) =>
  Object.entries(patch).every(([k, v]) => k === 'id' || (k === 'deleted_at' ? !!v === !!remote[k] : same(v, remote[k])));

export function createRowWriter(server: Server, storage: Pick<Storage, 'getItem' | 'setItem'> | null, newId: () => string) {
  let pending: Record<string, Pending> = {};
  try { pending = JSON.parse(storage?.getItem(KEY) ?? '{}') as Record<string, Pending>; } catch { pending = {}; }
  const listeners = new Set<() => void>();
  let conflicts: Pending[] = Object.values(pending).filter((p) => p.conflict);
  const put = (key: string, p: Pending | null) => {
    if (p) pending[key] = p; else delete pending[key];
    conflicts = Object.values(pending).filter((x) => x.conflict);
    try { storage?.setItem(KEY, JSON.stringify(pending)); } catch { /* full or blocked storage: memory only */ }
    listeners.forEach((l) => l());
  };

  /** rev -> rev produced by my own write on it, so that my quick second save is not a conflict. */
  const mine = new Map<string, Map<number, number>>();
  const rebase = (key: string, base: number | null) => {
    let b = base;
    while (b !== null && mine.get(key)?.has(b)) b = mine.get(key)!.get(b)!;
    return b;
  };
  const advanced = (key: string, from: number | null, to: unknown) => {
    if (from === null || typeof to !== 'number' || to <= from) return;
    if (!mine.has(key)) mine.set(key, new Map());
    mine.get(key)!.set(from, to);
  };

  const queue = new Map<string, Promise<unknown>>();   // one write at a time per row
  const inOrder = <T,>(key: string, job: () => Promise<T>): Promise<T> => {
    const next = (queue.get(key) ?? Promise.resolve()).then(job, job);
    queue.set(key, next.catch(() => undefined));
    return next;
  };

  /** `cached` = the row as this screen last read it. `overwrite` = backup import: no version check. */
  function prepare(table: string, input: Row, mode: Intent['mode'], cached?: Row, overwrite = false): Intent {
    const isNew = !input.id;
    const id = (input.id as string) || newId();
    const rev = (input.rev ?? cached?.rev) as number | undefined;
    const base = overwrite ? null : isNew ? 0 : rev ?? null;
    return { table, id, patch: { ...strip(input), id }, base, writeId: newId(), mode, overwrite };
  }

  function run(intent: Intent, userId: string | null = null): Promise<Row> {
    const { table, id, patch, writeId, mode } = intent;
    const key = `${table}:${id}`;
    return inOrder(key, async () => {
      const held = intent.overwrite ? undefined : pending[key];   // an import replaces the row, conflicted or not
      if (held?.conflict) {   // §2: editing a conflicted row changes «mine» and sends nothing
        const data = { ...held.data, ...patch };
        put(key, { ...held, data });
        return { ...held.conflict, ...data };
      }
      const sent = [...(held?.sent ?? []), writeId];
      let base = rebase(key, intent.base);
      for (let attempt = 0; ; attempt++) {
        put(key, { table, id, userId: userId ?? held?.userId ?? null, data: patch, sent, conflict: null });   // before the request leaves
        const body = { ...patch, base_rev: base, write_id: writeId };
        try {
          const row = mode === 'update' ? await server.update(table, id, body) : await server.upsert(table, body);
          advanced(key, base, row.rev);
          put(key, null);
          return row;
        } catch (e) {
          if (!isConflict(e)) throw e;
          const remote = await server.get(table, id);
          if (!remote) throw e;
          if (alreadyThere(patch, remote)) { put(key, null); return remote; }
          const state: SyncState = { data: patch, dirty: true, base_rev: base, write_id: writeId, sent: sent.slice(0, -1), conflict: null };
          const next = onPull(state, remote);
          if (!next.conflict && next.dirty && next.base_rev !== base && attempt === 0) { base = next.base_rev; continue; }   // an earlier write of mine had arrived
          put(key, { table, id, userId: (remote.user_id as string) ?? userId, data: patch, sent: [], conflict: remote });
          return { ...remote, ...patch };
        }
      }
    });
  }

  /** «نسختي» sends my fields on top of the newer row; «الأحدث» drops them. */
  function resolveConflict(table: string, id: string, choice: 'mine' | 'theirs'): Promise<void> {
    const key = `${table}:${id}`;
    return inOrder(key, async () => {
      const held = pending[key];
      if (!held?.conflict) return;
      if (choice === 'theirs') { put(key, null); return; }
      const base = held.conflict.rev as number;
      const writeId = newId();
      try {
        const row = await server.update(table, id, { ...held.data, base_rev: base, write_id: writeId });
        advanced(key, base, row.rev);
        put(key, null);
      } catch (e) {
        if (!isConflict(e)) throw e;
        const remote = await server.get(table, id);
        if (!remote) throw e;
        put(key, { ...held, conflict: remote });   // changed again meanwhile: ask again
      }
    });
  }

  return {
    prepare, run, resolveConflict,
    conflicts: () => conflicts,
    subscribe: (l: () => void) => { listeners.add(l); return () => { listeners.delete(l); }; },
  };
}
