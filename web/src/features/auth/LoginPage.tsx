// OWNER: Member 2 — sign in / sign up (e-mail + password).
import { useState, type FormEvent } from 'react';
import { Link, Navigate } from 'react-router-dom';
import { isDemo } from '@/shared/lib/env';
import { Button, Card, Input, Spinner } from '@/shared/ui';
import { useAuth } from './useAuth';
import { authErrorMessage, strings } from './strings';

export default function LoginPage() {
  const { session, loading, signIn, signUp } = useAuth();
  const [mode, setMode] = useState<'in' | 'up'>('in');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);

  if (loading) return <Spinner />;
  if (session) return <Navigate to="/today" replace />;

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setError(null); setInfo(null);
    const mail = email.trim();
    if (!mail || !password) return setError(strings.required);
    if (mode === 'up' && password.length < 6) return setError(strings.shortPassword);
    setBusy(true);
    try {
      if (mode === 'in') await signIn(mail, password);
      else {
        const { needsConfirmation } = await signUp(mail, password);
        if (needsConfirmation) { setInfo(strings.checkEmail); setMode('in'); }
      }
    } catch (err) {
      setError(authErrorMessage(err));
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="flex min-h-full items-center justify-center bg-canvas p-4">
      <div className="w-full max-w-sm">
        <div className="mb-6 text-center">
          <img src="/icon-192.png" alt="" className="mx-auto mb-3 h-16 w-16 rounded-2xl shadow" />
          <h1 className="text-2xl font-bold text-brand">{strings.appName}</h1>
          <p className="mt-1 text-sm text-muted">{strings.tagline}</p>
        </div>

        {isDemo ? (
          <Card className="text-center">
            <div className="font-medium">{strings.demoTitle}</div>
            <p className="my-2 text-sm text-muted">{strings.demoBody}</p>
            <Link to="/today" className="inline-block rounded-xl bg-brand px-4 py-2 text-sm font-medium text-white">{strings.demoGo}</Link>
          </Card>
        ) : (
          <Card>
            <h2 className="mb-3 text-lg font-bold">{mode === 'in' ? strings.signInTitle : strings.signUpTitle}</h2>
            <form onSubmit={submit} className="space-y-3" noValidate>
              <Input label={strings.email} type="email" dir="ltr" autoComplete="email" inputMode="email" value={email} onChange={(e) => setEmail(e.target.value)} />
              <Input
                label={strings.password}
                type="password" dir="ltr"
                autoComplete={mode === 'in' ? 'current-password' : 'new-password'}
                value={password} onChange={(e) => setPassword(e.target.value)}
              />
              {mode === 'up' && <p className="text-xs text-muted">{strings.passwordHint}</p>}
              {error && <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>}
              {info && <p role="status" className="rounded-lg bg-brand-light px-3 py-2 text-sm text-brand-dark">{info}</p>}
              <Button type="submit" className="w-full" disabled={busy}>
                {busy ? strings.working : mode === 'in' ? strings.signIn : strings.signUp}
              </Button>
            </form>
            <button
              type="button"
              className="mt-3 w-full text-center text-sm text-brand hover:underline"
              onClick={() => { setMode(mode === 'in' ? 'up' : 'in'); setError(null); setInfo(null); }}
            >
              {mode === 'in' ? strings.toSignUp : strings.toSignIn}
            </button>
          </Card>
        )}
      </div>
    </div>
  );
}
