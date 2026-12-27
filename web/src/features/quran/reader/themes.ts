// Member 3 (round N) — the three looks of the mushaf (contracts/mushaf.md §4).

export const THEMES = ['light', 'paper', 'night'] as const;
export type Theme = (typeof THEMES)[number];

export interface Palette {
  bg: string; ink: string; soft: string; mark: string; track: string; fill: string;
  frame: string; frameLine: string; frameBg: string; frameInk: string;
  /** the bars: surface, button, segmented track, chosen segment, main button and its text */
  bar: string; btn: string; seg: string; on: string; primary: string; onPrimary: string;
  /** behind the chosen ayah, and a row of its options sheet */
  highlight: string; item: string;
}

const PAPER: Palette = {
  bg: '#fbf8ef', ink: '#16201f', soft: '#4a5553', mark: '#0f5c5c', track: '#e4e9e7', fill: '#7fb5ad',
  frame: '#0f5c5c', frameLine: '#7fb5ad', frameBg: '#dcebe8', frameInk: '#0a3f3f',
  bar: '#ffffff', btn: '#eef2f1', seg: '#e4e9e7', on: '#ffffff', primary: '#0f5c5c', onPrimary: '#ffffff', highlight: '#dcebe8', item: '#eef2f1',
};

export const PALETTES: Record<Theme, Palette> = {
  light: { ...PAPER, bg: '#ffffff' },
  paper: PAPER,
  night: {
    bg: '#0f1716', ink: '#e8efed', soft: '#a9b8b5', mark: '#7fb5ad', track: '#1a2625', fill: '#7fb5ad',
    frame: '#7fb5ad', frameLine: '#0f5c5c', frameBg: '#1a2625', frameInk: '#e8efed',
    bar: '#1a2625', btn: '#0f1716', seg: '#0f1716', on: '#123b3b', primary: '#7fb5ad', onPrimary: '#0f1716',
    highlight: '#123b3b', item: '#223130',
  },
};

/** The saved look; without one: paper, or night when the dark mode of earlier rounds was on. */
export function themeFrom(saved: string | null, oldDark: string | null): Theme {
  const known = THEMES.find((t) => t === saved);
  return known ?? (oldDark === '1' ? 'night' : 'paper');
}
