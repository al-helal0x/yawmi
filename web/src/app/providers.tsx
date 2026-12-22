// OWNER: Member 2 — QueryClientProvider + realtime subscription while a session exists.
import { useEffect, useState, type ReactNode } from 'react';
import { MutationCache, QueryCache, QueryClient, QueryClientProvider, useQueryClient } from '@tanstack/react-query';
import { classify, errorCode, syncDiag, tableOfKey } from '@/features/settings/sync/syncDiag';
import { subscribeRealtime } from '@/shared/lib/useTable';
import { TABLES } from '@/shared/types/entities';
import { useAuth } from '@/features/auth/useAuth';

function RealtimeBridge() {
  const qc = useQueryClient();
  const { session } = useAuth();
  const signedIn = !!session;
  useEffect(() => {
    if (!signedIn) return;
    return subscribeRealtime(qc, TABLES); // returns the unsubscribe function
  }, [qc, signedIn]);
  return null;
}

/** Retries wait 1, 2, 4, 8 … seconds (at most 30). */
export const retryDelay = (attempt: number) => Math.min(1000 * 2 ** attempt, 30_000);
const isOnline = () => typeof navigator === 'undefined' || navigator.onLine !== false;
const logFailure = (err: unknown, key?: readonly unknown[]) => syncDiag.recordFailure({ kind: classify(err, isOnline()), table: tableOfKey(key), code: errorCode(err) });

/** Refetch everything when the connection returns (contract §9). Window focus is handled by react-query itself. */
function ConnectionBridge() {
  const qc = useQueryClient();
  useEffect(() => {
    const onOnline = () => { void qc.invalidateQueries(); };
    window.addEventListener('online', onOnline);
    return () => window.removeEventListener('online', onOnline);
  }, [qc]);
  return null;
}

export function Providers({ children }: { children: ReactNode }) {
  const [qc] = useState(
    () => new QueryClient({
      queryCache: new QueryCache({ onError: (e, q) => logFailure(e, q.queryKey), onSuccess: () => syncDiag.recordSuccess() }),
      mutationCache: new MutationCache({ onError: (e) => logFailure(e), onSuccess: () => syncDiag.recordSuccess() }),
      defaultOptions: { queries: { retry: 3, retryDelay, refetchOnWindowFocus: true, refetchOnReconnect: true, staleTime: 15_000 } },
    }),
  );
  return (
    <QueryClientProvider client={qc}>
      <RealtimeBridge />
      <ConnectionBridge />
      {children}
    </QueryClientProvider>
  );
}
