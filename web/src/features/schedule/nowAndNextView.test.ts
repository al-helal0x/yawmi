// OWNER: Member 2 — card texts (contract §8.1) and the block counter (§8.3).
import { describe, expect, it } from 'vitest';
import type { CurrentType, NowAndNext } from './engine/nowAndNext';
import { dayTotals } from './engine/buildDay';
import type { EngineBlock } from './engine/types';
import { nowAndNextView } from './nowAndNextView';

const view = (type: CurrentType, o: Partial<NowAndNext> = {}) =>
  nowAndNextView({ current: { type, title: 'محاضرة' }, next: null, suggestion: null, ...o });

describe('nowAndNextView', () => {
  it.each([
    ['event', 'محاضرة'], ['prayer', 'الصلاة'], ['gap', 'وقت فراغ'], ['commute', 'في الطريق'], ['margin', 'هامش'],
    ['sleep', 'وقت النوم'], ['before_window', 'قبل بداية اليوم'], ['after_window', 'بعد نهاية اليوم'],
  ] as [CurrentType, string][])('%s → %s, no other lines', (type, state) => {
    expect(view(type)).toEqual({ state, next: null, suggestion: null });
  });
  it('formats next and suggestion', () => {
    const v = view('gap', { next: { title: 'الباص', start: '10:45', minutes_left: 90 }, suggestion: { from: '09:00', to: '10:45', minutes: 105, usable_min: 94 } });
    expect(v.next).toBe('التالي: الباص بعد ساعة و30 دقيقة');
    expect(v.suggestion).toBe('الوقت المتاح: ساعة و45 دقيقة، الصالح منه: ساعة و34 دقيقة');
  });
});

describe('block counter', () => {
  const block = (source?: 'generated'): EngineBlock => ({
    routineId: null, eventId: null, title: 't', kind: 'prayer', start: '2026-11-17T05:00:00Z', end: '2026-11-17T05:30:00Z',
    placeId: null, companionGoalId: null, marginMin: null, source,
  });
  it('excludes generated blocks only', () => {
    expect(dayTotals([block(), block('generated')], []).blocksCount).toBe(1);
  });
});
