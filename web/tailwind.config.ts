import type { Config } from 'tailwindcss';

export default {
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        brand: { DEFAULT: '#0f5c5c', dark: '#0a3f3f', light: '#dcebe8', mid: '#7fb5ad' },
        accent: '#f59e0b',
        surface: '#ffffff',
        canvas: '#f4f6f5',
        ink: '#16201f',
        muted: '#4a5553',
        line: '#c5cecb',
        track: '#e4e9e7',
        fill: '#eef2f1',
        warn: '#e9b949',
        kind: { university: '#2563eb', course: '#7c3aed', commute: '#64748b', prayer: '#0f5c5c', sleep: '#334155', free: '#16a34a', work: '#ea580c', other: '#94a3b8' },
      },
      fontFamily: { sans: ['IBM Plex Sans Arabic', 'system-ui', 'sans-serif'] },
      borderRadius: { xl: '12px', '2xl': '16px' },
    },
  },
  plugins: [],
} satisfies Config;
