// OWNER: Member 2 — auth hook. Demo mode: a fixed fake user, no network.
import { useCallback, useEffect, useState } from 'react';
import type { Session } from '@supabase/supabase-js';
import { supabase } from '@/shared/lib/supabase';
import { isDemo } from '@/shared/lib/env';

export interface AuthUser { id: string; email?: string }
const DEMO_USER: AuthUser = { id: 'demo' };

export function useAuth() {
  const [session, setSession] = useState<Session | null>(null);
  const [loading, setLoading] = useState(!isDemo);

  useEffect(() => {
    if (isDemo) return;
    let alive = true;
    supabase.auth.getSession()
      .then(({ data }) => { if (alive) setSession(data.session); })
      .catch(() => { /* treated as signed out */ })
      .finally(() => { if (alive) setLoading(false); });
    const { data: sub } = supabase.auth.onAuthStateChange((_event, s) => { if (alive) setSession(s); });
    return () => { alive = false; sub.subscription.unsubscribe(); };
  }, []);

  const signIn = useCallback(async (email: string, password: string): Promise<void> => {
    if (isDemo) return;
    const { error } = await supabase.auth.signInWithPassword({ email, password });
    if (error) throw error;
  }, []);

  /** Resolves `{ needsConfirmation: true }` when the project requires e-mail confirmation. */
  const signUp = useCallback(async (email: string, password: string): Promise<{ needsConfirmation: boolean }> => {
    if (isDemo) return { needsConfirmation: false };
    const { data, error } = await supabase.auth.signUp({ email, password });
    if (error) throw error;
    return { needsConfirmation: !data.session };
  }, []);

  const signOut = useCallback(async (): Promise<void> => {
    if (isDemo) return;
    const { error } = await supabase.auth.signOut();
    if (error) throw error;
  }, []);

  const user: AuthUser | null = isDemo ? DEMO_USER : session?.user ? { id: session.user.id, email: session.user.email ?? undefined } : null;
  return { session: (isDemo ? null : session) as Session | null, user, loading, signIn, signUp, signOut };
}
