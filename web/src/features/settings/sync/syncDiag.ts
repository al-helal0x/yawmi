// OWNER: Member 2 — web connection log (contract phase4_field.md §9). Keeps the last 20 failed requests as {at, kind, table, code}:
// NO row content, NO e-mail, NO token, NO coordinates. Never persisted, never sent anywhere.
export const MAX_EVENTS = 20;
export const BANNER_AFTER = 2;
export type SyncKind = 'offline' | 'auth' | 'timeout' | 'remote_error';
export interface SyncEvent { at: string; kind: SyncKind; table: string | null; code: string }
export interface SyncSnapshot { lastSuccess: string | null; events: SyncEvent[]; consecutive: number }

/** A short, content-free code: an HTTP status or an error code/name, letters/digits/._- only. */
export function errorCode(err: unknown): string {
  const e = err as { code?: unknown; status?: unknown; statusCode?: unknown; name?: unknown } | null;
  const raw = e?.code ?? e?.status ?? e?.statusCode ?? e?.name ?? 'unknown';
  return String(raw).replace(/[^A-Za-z0-9._-]/g, '').slice(0, 40) || 'unknown';
}

export function classify(err: unknown, online: boolean): SyncKind {
  if (!online) return 'offline';
  const e = err as { status?: unknown; code?: unknown; name?: unknown } | null;
  const status = Number(e?.status);
  const code = String(e?.code ?? '');
  if (status === 401 || status === 403 || /^PGRST30|^PGRST301|JWT|auth/i.test(code)) return 'auth';
  if (/abort|timeout/i.test(String(e?.name ?? '')) || /timeout/i.test(code)) return 'timeout';
  return 'remote_error';
}

/** The table of a react-query key such as ['events'] (only the first element, only when it is a short identifier). */
export function tableOfKey(key: readonly unknown[] | undefined): string | null {
  const k = key?.[0];
  return typeof k === 'string' && /^[a-z_]{1,40}$/.test(k) ? k : null;
}

export function createSyncDiag() {
  let snap: SyncSnapshot = { lastSuccess: null, events: [], consecutive: 0 };
  const listeners = new Set<() => void>();
  const set = (s: SyncSnapshot) => { snap = s; listeners.forEach((l) => l()); };
  return {
    getSnapshot: () => snap,
    subscribe: (l: () => void) => { listeners.add(l); return () => { listeners.delete(l); }; },
    recordSuccess: (now: Date = new Date()) => { if (snap.consecutive === 0 && snap.lastSuccess && now.getTime() - Date.parse(snap.lastSuccess) < 1000) return; set({ ...snap, lastSuccess: now.toISOString(), consecutive: 0 }); },
    recordFailure: (e: { kind: SyncKind; table?: string | null; code: string }, now: Date = new Date()) =>
      set({ ...snap, consecutive: snap.consecutive + 1, events: [{ at: now.toISOString(), kind: e.kind, table: e.table ?? null, code: e.code }, ...snap.events].slice(0, MAX_EVENTS) }),
    reset: () => set({ lastSuccess: null, events: [], consecutive: 0 }),
  };
}
export const syncDiag = createSyncDiag();
export type SyncDiag = ReturnType<typeof createSyncDiag>;

/** The text the owner pastes to the manager: counts and codes only. */
export function diagnosticText(s: SyncSnapshot, ctx: { platform: string; online: boolean; now?: Date }): string {
  const lines = [
    'yawmi web diagnostics',
    `time: ${(ctx.now ?? new Date()).toISOString()}`,
    `platform: ${ctx.platform}`,
    `online: ${ctx.online ? 'yes' : 'no'}`,
    `last success: ${s.lastSuccess ?? 'none'}`,
    `consecutive failures: ${s.consecutive}`,
    `recent failures (${s.events.length}):`,
    ...s.events.map((e) => `${e.at} ${e.kind} table=${e.table ?? '-'} code=${e.code}`),
  ];
  return lines.join('\n');
}
