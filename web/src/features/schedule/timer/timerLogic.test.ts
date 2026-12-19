// OWNER: Member 2 — timer logic. Judge: contracts/test_vectors/timer_session.json (every case).
import { describe, expect, it } from 'vitest';
import vec from '../../../../../contracts/test_vectors/timer_session.json';
import {
  clearSession, elapsedSeconds, formatElapsed, isStale, loadSession, parseSession, planState, pomodoroPhase, saveSession, sessionMinutes,
  STALE_AFTER_S, TIMER_STORAGE_KEY, type TimerMode, type TimerSession,
} from './timerLogic';

describe('timer_session.json', () => {
  it.each(vec.session_minutes)('session_minutes $mode $elapsed_s s → $minutes', (c) => {
    expect(sessionMinutes(c.mode as TimerMode, c.elapsed_s)).toBe(c.minutes);
  });
  it.each(vec.pomodoro_phase)('pomodoro_phase $elapsed_s s', (c) => {
    expect(pomodoroPhase(c.elapsed_s)).toEqual({ phase: c.phase, cycle: c.cycle, remaining_s: c.remaining_s });
  });
  it.each(vec.plan_state)('plan_state $planned_min min at $elapsed_s s', (c) => {
    expect(planState(c.planned_min, c.elapsed_s)).toEqual({ reached: c.reached, remaining_s: c.remaining_s });
  });
});

describe('edges', () => {
  it('a session shorter than 30 seconds records nothing, in every mode', () => {
    for (const m of ['free', 'whole_gap', 'minutes', 'pomodoro'] as TimerMode[]) expect([sessionMinutes(m, 0), sessionMinutes(m, 29)]).toEqual([0, 0]);
  });
  it('bad input never goes negative', () => {
    expect([sessionMinutes('free', -50), sessionMinutes('pomodoro', Number.NaN), pomodoroPhase(-1).remaining_s]).toEqual([0, 0, 1500]);
  });
  it('formats elapsed time', () => { expect([formatElapsed(65), formatElapsed(3725)]).toEqual(['01:05', '1:02:05']); });
});

const session: TimerSession = { mode: 'pomodoro', startedAt: '2026-12-20T08:00:00.000Z', plannedMin: null, goal: { goalId: 'g1', title: 'قراءة', domain: 'reading' } };
const memory = (init: Record<string, string> = {}) => {
  const m = { ...init };
  return { getItem: (k: string) => m[k] ?? null, setItem: (k: string, v: string) => { m[k] = v; }, removeItem: (k: string) => { delete m[k]; }, m };
};

describe('session age (12 hours)', () => {
  const t0 = Date.parse(session.startedAt);
  it('elapsed comes from the clock, not a counter', () => { expect(elapsedSeconds(session, t0 + 90_000)).toBe(90); });
  it('a clock set backwards gives 0', () => { expect(elapsedSeconds(session, t0 - 5000)).toBe(0); });
  it('stale only after more than 12 hours', () => {
    expect([isStale(session, t0 + STALE_AFTER_S * 1000), isStale(session, t0 + STALE_AFTER_S * 1000 + 1000)]).toEqual([false, true]);
  });
});

describe('localStorage', () => {
  it('round-trips and clears', () => {
    const s = memory();
    saveSession(session, s);
    expect(Object.keys(s.m)).toEqual([TIMER_STORAGE_KEY]);
    expect(loadSession(s)).toEqual(session);
    clearSession(s);
    expect(loadSession(s)).toBeNull();
  });
  it('empty, corrupt or malformed content reads as no session', () => {
    expect(loadSession(memory())).toBeNull();
    expect(loadSession(null)).toBeNull();
    for (const raw of ['{', 'null', '[]', '{"mode":"x"}', JSON.stringify({ ...session, startedAt: 'nope' }), JSON.stringify({ ...session, plannedMin: -3 }),
      JSON.stringify({ ...session, goal: { title: 1 } })]) {
      expect(parseSession(raw)).toBeNull();
    }
  });
  it('a storage that throws never breaks the page', () => {
    const bad = { getItem: () => { throw new Error('x'); }, setItem: () => { throw new Error('x'); }, removeItem: () => { throw new Error('x'); } };
    expect(loadSession(bad)).toBeNull();
    expect(() => { saveSession(session, bad); clearSession(bad); }).not.toThrow();
  });
});
