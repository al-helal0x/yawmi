// Member 3 (round N) — the saved look and bookmarks (contracts/mushaf.md §4).
import { describe, expect, it } from 'vitest';
import { parseMarks } from './prefs';
import { PALETTES, themeFrom } from './themes';

describe('mushaf theme', () => {
  it('defaults to paper, or night when the old dark mode was on', () => {
    expect(themeFrom(null, null)).toBe('paper');
    expect(themeFrom(null, '0')).toBe('paper');
    expect(themeFrom(null, '1')).toBe('night');
  });
  it('keeps the chosen look and ignores an unknown one', () => {
    expect(themeFrom('light', '1')).toBe('light');
    expect(themeFrom('sepia', null)).toBe('paper');
  });
  it('uses the colours of the contract', () => {
    expect([PALETTES.light.bg, PALETTES.paper.bg, PALETTES.night.bg]).toEqual(['#ffffff', '#fbf8ef', '#0f1716']);
    expect([PALETTES.paper.ink, PALETTES.night.ink]).toEqual(['#16201f', '#e8efed']);
  });
});

describe('saved bookmarks', () => {
  it('reads a list and drops what is broken', () => {
    const good = { surah: 67, ayah: 2, at: 't1' };
    expect(parseMarks(JSON.stringify([good, null, { surah: '2' }]))).toEqual([good]);
    for (const raw of [null, '', 'x', '{}']) expect(parseMarks(raw)).toEqual([]);
  });
});
