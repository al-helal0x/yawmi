import { describe, expect, it } from 'vitest';
import type { TimelineItem } from './engine/buildDay';
import { consumeNewParam, restOfDay } from './todayView';

const at = (h: number) => `2026-12-25T${String(h).padStart(2, '0')}:00:00`;
const block = (s: number, e: number) => ({ type: 'block', block: { start: at(s), end: at(e) } }) as unknown as TimelineItem;
const gap = (s: number, e: number) => ({ type: 'gap', gap: { start: at(s), end: at(e) } }) as unknown as TimelineItem;
const day = [block(6, 8), gap(8, 10), block(10, 12), gap(12, 14), block(14, 16), gap(16, 18)];

describe('restOfDay', () => {
  it('starts at the current item and adds three', () => expect(restOfDay(day, new Date(at(9)))).toEqual(day.slice(1, 5)));
  it('moves on when an item ends', () => expect(restOfDay(day, new Date(at(10)))).toEqual(day.slice(2, 6)));
  it('starts at the first item before the day begins', () => expect(restOfDay(day, new Date(at(5)))).toEqual(day.slice(0, 4)));
  it('is empty after the last item', () => expect(restOfDay(day, new Date(at(19)))).toEqual([]));
});

describe('consumeNewParam', () => {
  it('removes only `new`', () => expect(consumeNewParam(new URLSearchParams('new=1&date=2026-12-26'))?.toString()).toBe('date=2026-12-26'));
  it('does nothing without new=1', () => {
    expect(consumeNewParam(new URLSearchParams(''))).toBeNull();
    expect(consumeNewParam(new URLSearchParams('new=0'))).toBeNull();
  });
});
