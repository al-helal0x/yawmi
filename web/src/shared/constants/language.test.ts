// OWNER: Manager. Contract phase4_prayer.md §7: no blaming or punishing wording in the prayer UI strings.
// Scans every file under web/src/features whose path contains both "prayer" and "strings"
// (e.g. features/schedule/strings.prayer.ts, features/settings/strings.prayer.ts, features/reports/strings.prayer.ts).
import { describe, expect, it } from 'vitest';

export const BANNED_AR = [
  'فشل', 'تأخر', 'ضاع', 'ضيع', 'ضيّع', 'فاتت', 'فاتك', 'فوّت', 'كسل', 'تقصير', 'قصّر', 'عقاب', 'عقوب', 'خسر', 'خسارة',
  'إهمال', 'مهمل', 'سيئ', 'سيء', 'ذنب', 'تفريط', 'تهاون', 'لم تصلّ', 'لم تلتزم', 'غبت',
];
export const BANNED_EN = ['failed', 'fail', 'late', 'lost', 'missed', 'miss', 'penalty', 'guilt', 'shame', 'lazy'];

// Raw source of every feature file (Vite glob: no Node typings needed). Only the prayer strings files are scanned.
const sources = import.meta.glob('/src/features/**/*.{ts,tsx}', { query: '?raw', import: 'default', eager: true }) as Record<string, string>;
const files = Object.keys(sources).filter((p) => {
  const l = p.toLowerCase();
  return !l.endsWith('.test.ts') && (l.includes('prayer') || l.includes('timer') || l.includes('habit') || l.includes('field') || l.includes('quran')) && l.includes('strings');
});
/** Content of every quoted literal in the file (strings only: identifiers and comments are not scanned). */
function literals(src: string): string[] {
  const out: string[] = [];
  const re = /(['"`])((?:\\.|(?!\1)[^\\\n])*)\1/g;
  let m: RegExpExecArray | null;
  while ((m = re.exec(src))) out.push(m[2]);
  return out;
}

describe('no blaming language in prayer strings (contract §7)', () => {
  it('finds the prayer strings files', () => { expect(files.length).toBeGreaterThan(0); });
  for (const f of files) {
    it(f, () => {
      const lits = literals(sources[f]);
      const hits: string[] = [];
      for (const s of lits) {
        for (const w of BANNED_AR) if (s.includes(w)) hits.push(`${w} ← ${s}`);
        for (const w of BANNED_EN) if (new RegExp(`\\b${w}\\b`, 'i').test(s)) hits.push(`${w} ← ${s}`);
      }
      expect(hits).toEqual([]);
    });
  }
});
