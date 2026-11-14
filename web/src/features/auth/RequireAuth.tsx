// OWNER: Member 2 — route guard.
//   Demo           → always passes.
//   signed out     → /login
//   no settings / no location → /onboarding (except when already there)
import type { ReactNode } from 'react';
import { Navigate, useLocation } from 'react-router-dom';
import { isDemo } from '@/shared/lib/env';
import { Button, Card, Spinner } from '@/shared/ui';
import { useAuth } from './useAuth';
import { useUserSettings } from '@/features/settings/useSettings';
import { strings as settingsStrings } from '@/features/settings/strings';

/** Rendered only once a session exists, so no settings query runs for signed-out visitors. */
function SettingsGate({ children }: { children: ReactNode }) {
  const { pathname } = useLocation();
  const { isConfigured, isLoading, isError, refetch } = useUserSettings();
  if (isLoading) return <Spinner />;
  if (isError) {
    return (
      <div className="flex h-full items-center justify-center p-6">
        <Card className="text-center">
          <p className="mb-3">{settingsStrings.loadFailed}</p>
          <Button onClick={() => void refetch()}>{settingsStrings.retry}</Button>
        </Card>
      </div>
    );
  }
  if (!isConfigured && pathname !== '/onboarding') return <Navigate to="/onboarding" replace />;
  return <>{children}</>;
}

export default function RequireAuth({ children }: { children: ReactNode }) {
  const { session, loading } = useAuth();
  if (isDemo) return <>{children}</>;
  if (loading) return <Spinner />;
  if (!session) return <Navigate to="/login" replace />;
  return <SettingsGate>{children}</SettingsGate>;
}
