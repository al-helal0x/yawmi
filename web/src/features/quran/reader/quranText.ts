// Member 3 (phase 4, round H) — reads the bundled Quran text (contracts/quran_reader.md §1).
// The text is returned exactly as written in the file: no normalising, trimming or cutting. No ayah is written in code.
import './font.css';

export const QURAN_TEXT_URL = '/quran/quran-uthmani.txt';

export interface QuranText {
  /** key = `${surah}:${ayah}` */
  ayat: Map<string, string>;
  /** the file's `#` lines without the leading mark: the source notice */
  notice: string;
}

/** `surah|ayah|text` per line; blank lines and `#` lines are not ayat. */
export function parseQuranText(raw: string): QuranText {
  const ayat = new Map<string, string>();
  const notice: string[] = [];
  for (const line of raw.replace(/^\uFEFF/, '').split('\n')) {
    const l = line.endsWith('\r') ? line.slice(0, -1) : line;
    if (l.trim() === '') continue;
    if (l.startsWith('#')) { notice.push(l.replace(/^# ?/, '').trimEnd()); continue; }
    const m = /^(\d+)\|(\d+)\|(.*)$/.exec(l);
    if (m) ayat.set(`${Number(m[1])}:${Number(m[2])}`, m[3]);
  }
  return { ayat, notice: notice.join('\n') };
}

/** A loader that reads the file once and keeps it; a failed read is not kept, so the next call tries again. */
export function createQuranLoader(fetchRaw: () => Promise<string>) {
  let cached: Promise<QuranText> | null = null;
  const load = (): Promise<QuranText> => {
    if (!cached) {
      cached = fetchRaw().then((raw) => {
        const text = parseQuranText(raw);
        // e.g. the app's index.html served in place of a missing file
        if (text.ayat.size === 0) throw new Error('quran text: no ayat in file');
        return text;
      });
      cached.catch(() => { cached = null; });
    }
    return cached;
  };
  return {
    /** ayat `from`..`to` (inclusive) of one surah; rejects when any of them is not in the file */
    async loadAyat(surah: number, from: number, to: number): Promise<string[]> {
      if (![surah, from, to].every(Number.isInteger) || from > to) throw new Error('quran text: invalid range');
      const { ayat } = await load();
      const out: string[] = [];
      for (let a = from; a <= to; a++) {
        const t = ayat.get(`${surah}:${a}`);
        if (t === undefined) throw new Error(`quran text: missing ${surah}:${a}`);
        out.push(t);
      }
      return out;
    },
    async loadNotice(): Promise<string> {
      return (await load()).notice;
    },
  };
}

const loader = createQuranLoader(async () => {
  const res = await fetch(QURAN_TEXT_URL);
  if (!res.ok) throw new Error(`quran text: ${res.status}`);
  return res.text();
});

export const loadAyat = (surah: number, from: number, to: number): Promise<string[]> => loader.loadAyat(surah, from, to);
export const loadQuranNotice = (): Promise<string> => loader.loadNotice();
