// OWNER: Manager — pure functions of contracts/sync_v2.md §2 (reference: tools/sync_reference.py, vectors: sync_v2.json).
export type Row = Record<string, unknown>;
export interface SyncState {
  data: Row; dirty: boolean; base_rev: number | null; write_id: string | null; sent: string[]; conflict: Row | null;
}
const META = new Set(['rev', 'base_rev', 'write_id', 'updated_at', 'created_at', 'user_id']);
export const content = (row: Row): Row => Object.fromEntries(Object.entries(row).filter(([k]) => !META.has(k)));

/** Equality of JSON values; object keys in any order. */
export function same(a: unknown, b: unknown): boolean {
  if (a === b) return true;
  if (!a || !b || typeof a !== 'object' || typeof b !== 'object' || Array.isArray(a) !== Array.isArray(b)) return false;
  const x = a as Row, y = b as Row, keys = Object.keys(x);
  return keys.length === Object.keys(y).length && keys.every((k) => k in y && same(x[k], y[k]));
}

const clean = (remote: Row): SyncState => ({ data: content(remote), dirty: false, base_rev: remote.rev as number, write_id: null, sent: [], conflict: null });

export function edit(state: SyncState | null, data: Row, writeId: string): SyncState {
  if (!state) return { data, dirty: true, base_rev: 0, write_id: writeId, sent: [], conflict: null };
  return { ...state, data, dirty: true, write_id: writeId };
}
/** What is sent, or null when nothing may be sent. */
export function payload(state: SyncState | null): Row | null {
  if (!state || !state.dirty || state.conflict) return null;
  return { ...state.data, base_rev: state.base_rev, write_id: state.write_id };
}
export function markSent(state: SyncState): SyncState {
  const w = state.write_id as string;
  return { ...state, sent: state.sent.includes(w) ? state.sent : [...state.sent, w] };
}
export function afterPush(state: SyncState, sentWriteId: string, server: Row): SyncState {
  return state.write_id === sentWriteId ? clean(server) : { ...state, base_rev: server.rev as number, sent: [] };
}
export function onPull(state: SyncState | null, remote: Row): SyncState {
  if (!state) return clean(remote);
  const base = state.base_rev, rev = remote.rev as number;
  if (base !== null && rev < base) return state;
  if (!state.dirty) return clean(remote);
  if (base !== null && rev === base) return state;
  if (same(content(remote), state.data) || (remote.write_id != null && remote.write_id === state.write_id)) return clean(remote);   // null never matches null
  if (state.sent.includes(remote.write_id as string)) return { ...state, base_rev: rev, sent: [], conflict: null };
  return { ...state, conflict: remote };
}
export function resolve(state: SyncState, choice: 'mine' | 'theirs', writeId?: string): SyncState {
  const remote = state.conflict as Row;
  if (choice === 'theirs') return clean(remote);
  return { ...state, base_rev: remote.rev as number, write_id: writeId ?? null, sent: [], conflict: null };
}
