// OWNER: Member 2 — QueryClientProvider + realtime subscription while a session exists.
import { useEffect, useState, type ReactNode } from 'react';
import { QueryClient, QueryClientProvider, useQueryClient } from '@tanstack/react-query';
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

export function Providers({ children }: { children: ReactNode }) {
  const [qc] = useState(
    () => new QueryClient({ defaultOptions: { queries: { retry: 1, refetchOnWindowFocus: false, staleTime: 15_000 } } }),
  );
  return (
    <QueryClientProvider client={qc}>
      <RealtimeBridge />
      {children}
    </QueryClientProvider>
  );
}
