import type { Config } from 'tailwindcss';

export default {
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        brand: { DEFAULT: '#0f766e', dark: '#115e59', light: '#ccfbf1' },
        accent: '#f59e0b',
        surface: '#ffffff',
        canvas: '#f8fafc',
        ink: '#0f172a',
        muted: '#64748b',
        kind: { university: '#2563eb', course: '#7c3aed', commute: '#64748b', prayer: '#0f766e', sleep: '#334155', free: '#16a34a', work: '#ea580c', other: '#94a3b8' },
      },
      fontFamily: { sans: ['Tajawal', 'system-ui', 'sans-serif'] },
      borderRadius: { xl: '14px' },
    },
  },
  plugins: [],
} satisfies Config;
