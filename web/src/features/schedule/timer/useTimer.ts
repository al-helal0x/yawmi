// OWNER: Member 2 — timer session state. Duration = device clock − stored start time (no in-memory counter), so it survives closing the page.
import { useCallback, useEffect, useState } from 'react';
import { useLogActivity } from '../hooks';
import { TIMER } from '../strings.timer';
import {
  clearSession, elapsedSeconds, loadSession, saveSession, sessionMinutes, TIMER_STORAGE_KEY,
  type TimerGoal, type TimerMode, type TimerSession,
} from './timerLogic';

export interface StartInput { mode: TimerMode; plannedMin?: number; goal?: TimerGoal | null }
export type StopResult = { ok: true; minutes: number } | { ok: false };

export function useTimer() {
  const logger = useLogActivity();
  const [session, setSession] = useState<TimerSession | null>(() => loadSession());
  const [nowMs, setNowMs] = useState(() => Date.now());

  useEffect(() => {
    if (!session) return;
    setNowMs(Date.now());
    const t = setInterval(() => setNowMs(Date.now()), 1000);
    return () => clearInterval(t);
  }, [session]);

  // Another tab started / stopped the session.
  useEffect(() => {
    const onStorage = (e: StorageEvent) => { if (e.key === TIMER_STORAGE_KEY || e.key === null) setSession(loadSession()); };
    window.addEventListener('storage', onStorage);
    return () => window.removeEventListener('storage', onStorage);
  }, []);

  const start = useCallback((i: StartInput) => {
    const s: TimerSession = {
      mode: i.mode, startedAt: new Date().toISOString(),
      plannedMin: i.mode === 'whole_gap' || i.mode === 'minutes' ? (i.plannedMin && i.plannedMin > 0 ? Math.floor(i.plannedMin) : null) : null,
      goal: i.goal ?? null,
    };
    saveSession(s);
    setSession(s);
    setNowMs(Date.now());
  }, []);

  /** Writes ONE activity (done) when the minutes are > 0, otherwise nothing. `endMs` lets an old session be closed at a chosen time. */
  const stop = useCallback(async (endMs: number = Date.now()): Promise<StopResult> => {
    if (!session) return { ok: true, minutes: 0 };
    const end = Math.max(endMs, Date.parse(session.startedAt));
    const minutes = sessionMinutes(session.mode, Math.floor((end - Date.parse(session.startedAt)) / 1000));
    if (minutes > 0) {
      try {
        await logger.log({
          goalId: session.goal?.goalId ?? null, title: session.goal?.title ?? TIMER.freeTitle, domain: session.goal?.domain ?? 'other',
          minutes, startedAt: session.startedAt,
        });
      } catch { return { ok: false }; }   // the session is kept so nothing is lost
    }
    clearSession();
    setSession(null);
    return { ok: true, minutes };
  }, [session, logger]);

  const cancel = useCallback(() => { clearSession(); setSession(null); }, []);

  return { session, elapsedS: session ? elapsedSeconds(session, nowMs) : 0, nowMs, start, stop, cancel, isPending: logger.isPending };
}
export type TimerApi = ReturnType<typeof useTimer>;
