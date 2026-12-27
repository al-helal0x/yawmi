// Member 3 (round N) — the bars a tap shows (contracts/mushaf.md §4, design/screens/quran/tools.png).
import { useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { SURAH_NAMES } from '@/shared/quran/data';
import { PAGE_COUNT, pageInfo, toArabicDigits } from './pages';
import { FONT_SIZES } from './prefs';
import { strings as s } from './strings';
import { THEMES, type Palette, type Theme } from './themes';

const BTN = 'inline-flex min-h-11 min-w-11 items-center justify-center rounded-xl px-3 disabled:opacity-40';
const INDEX = '/quran/read';

interface TopProps { c: Palette; title: string; subtitle: string; marked: boolean; onMark: () => void }

export function TopBar({ c, title, subtitle, marked, onMark }: TopProps) {
  return (
    <div data-tools className="flex items-center gap-2 px-4 py-3" style={{ background: c.bar }}>
      <Link to={INDEX} className={BTN} style={{ background: c.btn }} aria-label={s.goBack}>›</Link>
      <div className="min-w-0 flex-1">
        <div className="truncate text-[15px] font-semibold">{title}</div>
        <div className="text-xs" style={{ color: c.soft }}>{subtitle}</div>
      </div>
      <button type="button" className={`${BTN} text-sm`} aria-pressed={marked} onClick={onMark}
        style={marked ? { background: c.primary, color: c.onPrimary } : { background: c.btn }}>{s.bookmark}</button>
    </div>
  );
}

interface SheetProps {
  c: Palette;
  page: number;
  step: number;
  theme: Theme;
  onPage: (page: number) => void;
  onStep: (step: number) => void;
  onTheme: (theme: Theme) => void;
  /** the button is drawn only when the page can recite */
  onRecite?: () => void;
}

export function ToolsSheet({ c, page, step, theme, onPage, onStep, onTheme, onRecite }: SheetProps) {
  // the slider's value while it is being dragged; the page turns when it is released
  const [value, setValue] = useState(page);
  const slider = useRef<HTMLInputElement>(null);
  const commit = useRef(onPage);
  commit.current = onPage;

  useEffect(() => setValue(page), [page]);
  useEffect(() => {
    // React's onChange fires on every move; the native "change" fires once, on release
    const el = slider.current;
    if (!el) return;
    const done = () => commit.current(Number(el.value));
    el.addEventListener('change', done);
    return () => el.removeEventListener('change', done);
  }, []);

  const surah = SURAH_NAMES[(pageInfo(value)?.groups[0].surah ?? 1) - 1];
  const soft = { background: c.btn };

  return (
    <div data-tools className="flex max-h-[70%] shrink-0 flex-col gap-3 overflow-y-auto rounded-t-[18px] p-4 text-sm" style={{ background: c.bar }}>
      <label className="block text-xs" style={{ color: c.soft }}>
        <span className="flex justify-between gap-2">
          <b style={{ color: c.ink }}>{`${s.pageLabel(toArabicDigits(value))} · ${surah}`}</b>
          <span>{s.outOf(toArabicDigits(PAGE_COUNT))}</span>
        </span>
        <input ref={slider} type="range" dir="rtl" min={1} max={PAGE_COUNT} value={value} aria-label={s.slider}
          className="-my-2 h-11 w-full touch-none" style={{ accentColor: c.primary }} onChange={(e) => setValue(Number(e.target.value))} />
      </label>
      <div className="flex gap-2">
        <button type="button" className={`${BTN} flex-1`} style={soft} aria-label={s.smaller} disabled={step === 0} onClick={() => onStep(step - 1)}>أ−</button>
        <button type="button" className={`${BTN} flex-1`} style={soft} aria-label={s.larger} disabled={step === FONT_SIZES.length - 1} onClick={() => onStep(step + 1)}>أ+</button>
      </div>
      <div className="flex gap-1 rounded-xl p-1" style={{ background: c.seg }} role="group" aria-label={s.themeGroup}>
        {THEMES.map((t) => (
          <button key={t} type="button" aria-pressed={theme === t} onClick={() => onTheme(t)}
            className={`min-h-11 flex-1 rounded-lg ${theme === t ? 'font-semibold' : ''}`}
            style={theme === t ? { background: c.on } : undefined}>{s.themes[t]}</button>
        ))}
      </div>
      <div className="flex gap-2">
        <Link to={INDEX} className={`${BTN} flex-1`} style={soft}>{s.index}</Link>
        {onRecite && (
          <button type="button" className={`${BTN} flex-[2]`} style={{ background: c.primary, color: c.onPrimary }} onClick={onRecite}>{s.recitePage}</button>
        )}
      </div>
    </div>
  );
}
