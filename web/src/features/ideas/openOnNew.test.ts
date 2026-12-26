// Member 3 (phase 4, round H) — `?new=1` is read once and removed; other parameters stay.
import { describe, expect, it } from 'vitest';
import { withoutNew } from './openOnNew';

describe('?new=1', () => {
  it('removes new and keeps the rest', () => {
    expect(withoutNew(new URLSearchParams('new=1'))?.toString()).toBe('');
    expect(withoutNew(new URLSearchParams('a=2&new=1'))?.toString()).toBe('a=2');
  });
  it('does nothing without new=1', () => {
    for (const q of ['', 'new=0', 'new', 'a=1']) expect(withoutNew(new URLSearchParams(q))).toBeNull();
  });
  it('does not change its input', () => {
    const p = new URLSearchParams('new=1');
    withoutNew(p);
    expect(p.get('new')).toBe('1');
  });
});
