// OWNER: Member 2 — connection log (contract §9): last 20 failures, no content, banner threshold, retry delays.
import { describe, expect, it } from 'vitest';
import { BANNER_AFTER, classify, createSyncDiag, diagnosticText, errorCode, MAX_EVENTS, tableOfKey } from './syncDiag';
import { retryDelay } from '@/app/providers';

describe('sync log', () => {
  it('keeps only the newest 20 failures', () => {
    const d = createSyncDiag();
    for (let i = 0; i < 25; i++) d.recordFailure({ kind: 'remote_error', table: 'events', code: `E${i}` }, new Date(2026, 11, 1, 0, i));
    const s = d.getSnapshot();
    expect([s.events.length, s.events[0].code, s.events[MAX_EVENTS - 1].code, s.consecutive]).toEqual([20, 'E24', 'E5', 25]);
  });
  it('the banner starts at 2 in a row and a success resets the count', () => {
    const d = createSyncDiag();
    d.recordFailure({ kind: 'offline', code: 'x' });
    expect(d.getSnapshot().consecutive < BANNER_AFTER).toBe(true);
    d.recordFailure({ kind: 'offline', code: 'x' });
    expect(d.getSnapshot().consecutive >= BANNER_AFTER).toBe(true);
    d.recordSuccess(new Date('2026-12-20T10:00:00Z'));
    expect(d.getSnapshot()).toMatchObject({ consecutive: 0, lastSuccess: '2026-12-20T10:00:00.000Z' });
    expect(d.getSnapshot().events).toHaveLength(2);   // the log of past failures stays
  });
  it('notifies subscribers', () => {
    const d = createSyncDiag();
    let n = 0;
    const off = d.subscribe(() => { n++; });
    d.recordFailure({ kind: 'auth', code: '401' });
    off();
    d.recordFailure({ kind: 'auth', code: '401' });
    expect(n).toBe(1);
  });
});

describe('what is recorded', () => {
  it('a code never contains message text', () => {
    expect(errorCode({ code: 'PGRST301', message: 'JWT expired for a@b.com' })).toBe('PGRST301');
    expect(errorCode({ status: 503 })).toBe('503');
    expect(errorCode(new TypeError('Failed to fetch https://x.supabase.co/?apikey=SECRET'))).toBe('TypeError');
    expect(errorCode({ code: 'a b/c?token=SECRET' })).toBe('abctokenSECRET'.slice(0, 40));
    expect(errorCode(null)).toBe('unknown');
  });
  it('classifies offline, auth, timeout and the rest', () => {
    expect([classify(new Error('x'), false), classify({ status: 401 }, true), classify({ code: 'PGRST301' }, true), classify({ name: 'AbortError' }, true), classify({ status: 500 }, true)])
      .toEqual(['offline', 'auth', 'auth', 'timeout', 'remote_error']);
  });
  it('only a short identifier is taken from a query key', () => {
    expect([tableOfKey(['events']), tableOfKey(['prayer-times', '2026-12-20']), tableOfKey(undefined), tableOfKey([{ a: 1 }])]).toEqual(['events', null, null, null]);
  });
  it('the diagnostic text has counts and codes only', () => {
    const d = createSyncDiag();
    d.recordFailure({ kind: 'remote_error', table: 'goals', code: '503' }, new Date('2026-12-20T10:00:00Z'));
    const t = diagnosticText(d.getSnapshot(), { platform: 'test-agent', online: true, now: new Date('2026-12-20T10:05:00Z') });
    expect(t).toContain('2026-12-20T10:00:00.000Z remote_error table=goals code=503');
    expect(t).toContain('consecutive failures: 1');
    expect(t).not.toMatch(/@|token|apikey|latitude|longitude/i);
  });
});

describe('retry back-off', () => {
  it('grows 1, 2, 4, 8 seconds and stops at 30', () => {
    expect([0, 1, 2, 3, 5, 10].map(retryDelay)).toEqual([1000, 2000, 4000, 8000, 30000, 30000]);
  });
});
