// OWNER: Member 2 — pure timer logic (contract phase4_timer_habit.md §1, vector timer_session.json). Integers only.
import type { GoalDomain } from '@/shared/types/enums';

export type TimerMode = 'free' | 'whole_gap' | 'minutes' | 'pomodoro';
export const TIMER_MODES: TimerMode[] = ['free', 'whole_gap', 'minutes', 'pomodoro'];
export const FOCUS_S = 1500;
export const CYCLE_S = 1800;
export const STALE_AFTER_S = 12 * 3600;
export const TIMER_STORAGE_KEY = 'yawmi.timer.v1';

const clamp0 = (n: number) => (Number.isFinite(n) && n > 0 ? Math.floor(n) : 0);

/** Seconds of focus inside `elapsedS` of a pomodoro run (25 focus + 5 break, repeating). */
export function focusSeconds(elapsedS: number): number {
  const e = clamp0(elapsedS);
  return Math.floor(e / CYCLE_S) * FOCUS_S + Math.min(e % CYCLE_S, FOCUS_S);
}

/** Minutes written to the activity: floor((2S+60)/120), S = elapsed seconds (focus only in pomodoro). 0 = record nothing. */
export function sessionMinutes(mode: TimerMode, elapsedS: number): number {
  const s = mode === 'pomodoro' ? focusSeconds(elapsedS) : clamp0(elapsedS);
  return Math.floor((2 * s + 60) / 120);
}

export function pomodoroPhase(elapsedS: number): { phase: 'focus' | 'break'; cycle: number; remaining_s: number } {
  const e = clamp0(elapsedS);
  const r = e % CYCLE_S;
  const cycle = Math.floor(e / CYCLE_S) + 1;
  return r < FOCUS_S ? { phase: 'focus', cycle, remaining_s: FOCUS_S - r } : { phase: 'break', cycle, remaining_s: CYCLE_S - r };
}

export function planState(plannedMin: number, elapsedS: number): { reached: boolean; remaining_s: number } {
  const planned = plannedMin * 60;
  const e = clamp0(elapsedS);
  return { reached: e >= planned, remaining_s: Math.max(0, planned - e) };
}

/** '1:05:09' or '05:09' (digits are Western, as everywhere in the app). */
export function formatElapsed(totalS: number): string {
  const t = clamp0(totalS);
  const p = (n: number) => String(n).padStart(2, '0');
  const h = Math.floor(t / 3600);
  return h > 0 ? `${h}:${p(Math.floor((t % 3600) / 60))}:${p(t % 60)}` : `${p(Math.floor(t / 60))}:${p(t % 60)}`;
}

// ---- the stored session (device-local, never synced) ----
export interface TimerGoal { goalId: string | null; title: string; domain: GoalDomain }
export interface TimerSession { mode: TimerMode; startedAt: string; plannedMin: number | null; goal: TimerGoal | null }

export const elapsedSeconds = (s: TimerSession, nowMs: number): number => clamp0((nowMs - Date.parse(s.startedAt)) / 1000);
export const isStale = (s: TimerSession, nowMs: number): boolean => elapsedSeconds(s, nowMs) > STALE_AFTER_S;

const DOMAINS: string[] = ['reading', 'skill', 'quran', 'study', 'course', 'other'];

/** Anything unreadable or malformed gives null (the page then behaves as if there were no session). */
export function parseSession(raw: string | null): TimerSession | null {
  if (!raw) return null;
  try {
    const o = JSON.parse(raw) as Record<string, unknown>;
    if (!o || typeof o !== 'object') return null;
    if (!TIMER_MODES.includes(o.mode as TimerMode)) return null;
    if (typeof o.startedAt !== 'string' || !Number.isFinite(Date.parse(o.startedAt))) return null;
    const planned = o.plannedMin;
    if (planned != null && !(Number.isInteger(planned) && (planned as number) > 0)) return null;
    let goal: TimerGoal | null = null;
    if (o.goal != null) {
      const g = o.goal as Record<string, unknown>;
      if (typeof g.title !== 'string' || !DOMAINS.includes(g.domain as string) || (g.goalId != null && typeof g.goalId !== 'string')) return null;
      goal = { goalId: (g.goalId as string | null) ?? null, title: g.title, domain: g.domain as GoalDomain };
    }
    return { mode: o.mode as TimerMode, startedAt: o.startedAt, plannedMin: (planned as number | null | undefined) ?? null, goal };
  } catch { return null; }
}

type StorageLike = Pick<Storage, 'getItem' | 'setItem' | 'removeItem'>;
const deviceStorage = (): StorageLike | null => { try { return typeof localStorage === 'undefined' ? null : localStorage; } catch { return null; } };

export function loadSession(storage: StorageLike | null = deviceStorage()): TimerSession | null {
  try { return storage ? parseSession(storage.getItem(TIMER_STORAGE_KEY)) : null; } catch { return null; }
}
export function saveSession(s: TimerSession, storage: StorageLike | null = deviceStorage()): void {
  try { storage?.setItem(TIMER_STORAGE_KEY, JSON.stringify(s)); } catch { /* the session still runs in memory */ }
}
export function clearSession(storage: StorageLike | null = deviceStorage()): void {
  try { storage?.removeItem(TIMER_STORAGE_KEY); } catch { /* nothing to clear */ }
}
