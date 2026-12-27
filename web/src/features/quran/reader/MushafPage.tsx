// Member 3 (round N) — one mushaf page (contracts/mushaf.md §3, design/screens/quran/page.png).
import { useEffect, useRef, useState, type PointerEvent as ReactPointerEvent } from 'react';
import { useNavigate } from 'react-router-dom';
import { SURAH_NAMES } from '@/shared/quran/data';
import { AYAH_COUNTS, MEDINAN_SURAHS } from '@/shared/quran/surahMeta';
import { classifyGesture } from './gesture';
import { ToolsSheet, TopBar } from './MushafTools';
import { splitBasmala, toggle } from './mushaf';
import { PAGE_COUNT, toArabicDigits, type PageInfo } from './pages';
import { FONT_SIZES, bookmarks, fontStep, saveBookmarks, saveFontStep, saveLastPage, saveTheme, theme as savedTheme } from './prefs';
import { loadAyat } from './quranText';
import { strings as s } from './strings';
import { PALETTES, type Theme } from './themes';

const QURAN_FONT = 'AmiriQuran, serif';

type Load = { key: string; texts: string[][] | null };

export default function MushafPage({ info }: { info: PageInfo }) {
  const navigate = useNavigate();
  const [step, setStep] = useState(fontStep);
  const [theme, setTheme] = useState(savedTheme);
  const [marks, setMarks] = useState(bookmarks);
  const [tools, setTools] = useState(false);
  const [attempt, setAttempt] = useState(0);
  const [load, setLoad] = useState<Load>({ key: '', texts: null });
  const scroller = useRef<HTMLDivElement>(null);
  const press = useRef<{ id: number; x: number; y: number; t: number } | null>(null);
  const key = `${info.page}/${attempt}`;
  // a result belonging to another page is never shown under this page's header
  const loading = load.key !== key;
  const c = PALETTES[theme];

  useEffect(() => {
    let live = true;
    Promise.all(info.groups.map((g) => loadAyat(g.surah, g.from, g.to))).then(
      (texts) => { if (live) setLoad({ key, texts }); },
      () => { if (live) setLoad({ key, texts: null }); },
    );
    return () => { live = false; };
  }, [info, key]);

  useEffect(() => {
    saveLastPage(info.page);
    if (scroller.current) scroller.current.scrollTop = 0;
  }, [info.page]);

  // flipping replaces the history entry, so the browser's back leaves the mushaf instead of retracing pages
  const turn = (to: number) => {
    if (to >= 1 && to <= PAGE_COUNT) navigate(`/quran/read?page=${to}`, { replace: true });
  };

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.altKey || e.ctrlKey || e.metaKey || e.shiftKey) return;
      if (e.target instanceof Element && e.target.closest('input, textarea, select, [role="dialog"]')) return;
      if (e.key === 'ArrowLeft') turn(info.page + 1);
      else if (e.key === 'ArrowRight') turn(info.page - 1);
      else if (e.key === 'Escape') setTools(false);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  });

  const onDown = (e: ReactPointerEvent) => {
    const onControl = e.target instanceof Element && e.target.closest('a, button, [data-tools]');
    press.current = !e.isPrimary || e.button !== 0 || onControl ? null : { id: e.pointerId, x: e.clientX, y: e.clientY, t: e.timeStamp };
  };
  const onUp = (e: ReactPointerEvent) => {
    const p = press.current;
    press.current = null;
    if (!p || p.id !== e.pointerId) return;
    const g = classifyGesture(e.clientX - p.x, e.clientY - p.y, e.timeStamp - p.t);
    if (g === 'next') turn(info.page + 1);
    else if (g === 'prev') turn(info.page - 1);
    else if (g === 'tap') setTools((v) => !v);
  };

  const resize = (n: number) => { setStep(n); saveFontStep(n); };
  const restyle = (next: Theme) => { setTheme(next); saveTheme(next); };
  const first = info.groups[0];
  const marked = marks.some((m) => m.surah === first.surah && m.ayah === first.from);
  const mark = () => {
    const next = toggle(marks, first.surah, first.from, new Date().toISOString());
    setMarks(next);
    saveBookmarks(next);
  };
  const title = info.groups.map((g) => s.surah(SURAH_NAMES[g.surah - 1])).join('، ');
  const juz = info.juzFrom === info.juzTo
    ? s.juzLabel(toArabicDigits(info.juzFrom))
    : s.juzLabel(`${toArabicDigits(info.juzFrom)}–${toArabicDigits(info.juzTo)}`);
  const tool = 'inline-flex min-h-11 min-w-11 items-center justify-center rounded-xl px-3 text-sm';
  const hidden = 'sr-only focus:not-sr-only focus:inline-flex focus:min-h-11 focus:items-center focus:px-3';

  return (
    <div
      dir="rtl"
      className="fixed inset-0 z-30 flex select-none flex-col pt-[env(safe-area-inset-top)] pb-[env(safe-area-inset-bottom)] md:relative md:inset-auto md:mx-auto md:h-[calc(100dvh-3rem)] md:max-w-xl md:overflow-hidden md:rounded-2xl"
      style={{ background: c.bg, color: c.ink, touchAction: 'pan-y' }}
      onPointerDown={onDown}
      onPointerUp={onUp}
      onPointerCancel={() => { press.current = null; }}
    >
      {/* the same actions for keyboard and screen reader users; nothing is visible until focused */}
      <div className="absolute inset-x-0 top-0 z-20 flex justify-center gap-2" style={{ background: c.bg }}>
        <button type="button" className={hidden} aria-expanded={tools} onClick={() => setTools(!tools)}>{s.tools}</button>
        <button type="button" className={hidden} disabled={info.page === 1} onClick={() => turn(info.page - 1)}>{s.prev}</button>
        <button type="button" className={hidden} disabled={info.page === PAGE_COUNT} onClick={() => turn(info.page + 1)}>{s.next}</button>
      </div>

      {tools ? (
        <div className="pb-3">
          <TopBar c={c} title={title} subtitle={`${juz} · ${s.pageLabel(toArabicDigits(info.page))}`} marked={marked} onMark={mark} />
        </div>
      ) : (
        <header className="flex justify-between gap-3 px-6 pb-2 pt-4 text-xs" style={{ color: c.soft }}>
          <span className="truncate">{title}</span>
          <span className="shrink-0">{juz}</span>
        </header>
      )}

      <div ref={scroller} className="min-h-0 flex-1 touch-pan-y overflow-y-auto">
        {loading ? (
          <div className="py-10 text-center text-sm" role="status" style={{ color: c.soft }}>{s.loading}</div>
        ) : load.texts === null ? (
          <div className="space-y-3 px-6 py-8 text-center">
            <p className="text-sm" role="status">{s.unavailable}</p>
            <ul className="text-sm" style={{ color: c.soft }}>
              {info.groups.map((g) => <li key={g.surah}>{s.surah(SURAH_NAMES[g.surah - 1])}: {s.ayahRange(g.from, g.to)}</li>)}
            </ul>
            <button type="button" className={`${tool} border`} style={{ borderColor: c.track }} onClick={() => setAttempt(attempt + 1)}>{s.retry}</button>
          </div>
        ) : (
          info.groups.map((g, i) => {
            const texts = load.texts?.[i] ?? [];
            const basmala = texts.length > 0 ? splitBasmala(g.surah, g.from, texts[0]).basmala : null;
            const name = SURAH_NAMES[g.surah - 1];
            const count = AYAH_COUNTS[g.surah - 1];
            return (
              <section key={g.surah} aria-label={s.surah(name)}>
                {g.from === 1 && (
                  <div className="mx-5 mt-1 rounded-xl border p-[3px]" style={{ borderColor: c.frame }}>
                    <div className="flex items-center justify-between gap-2 rounded-[9px] border px-3.5 py-0.5" style={{ borderColor: c.frameLine, background: c.frameBg, color: c.frameInk }}>
                      <span className="text-[11px]">{MEDINAN_SURAHS.has(g.surah) ? s.medinan : s.meccan}</span>
                      <h2 className="text-[21px] leading-[2]" style={{ fontFamily: QURAN_FONT }}>{s.surahTitle(name)}</h2>
                      <span className="text-[11px]">{s.ayahCount(count, toArabicDigits(count))}</span>
                    </div>
                  </div>
                )}
                {basmala !== null && (
                  <p lang="ar" className="p-2 text-center leading-[2]" style={{ fontFamily: QURAN_FONT, fontSize: FONT_SIZES[step] - 1 }}>{basmala}</p>
                )}
                <p lang="ar" className="px-[22px] text-justify leading-[2.25]" style={{ fontFamily: QURAN_FONT, fontSize: FONT_SIZES[step] }}>
                  {texts.map((text, k) => (
                    <span key={g.from + k}>
                      {splitBasmala(g.surah, g.from + k, text).rest}
                      <span style={{ color: c.mark }}>{` \u06DD${toArabicDigits(g.from + k)} `}</span>
                    </span>
                  ))}
                </p>
              </section>
            );
          })
        )}
      </div>

      {tools ? (
        <ToolsSheet c={c} page={info.page} step={step} theme={theme} onPage={turn} onStep={resize} onTheme={restyle} />
      ) : (
        <footer className="px-6 pb-3.5 pt-2">
          <div className="flex h-[3px] overflow-hidden rounded-sm" style={{ background: c.track }} role="progressbar" aria-label={s.position} aria-valuemin={1} aria-valuemax={PAGE_COUNT} aria-valuenow={info.page}>
            <div className="rounded-sm" style={{ flexGrow: info.page, background: c.fill }} />
            <div style={{ flexGrow: PAGE_COUNT - info.page }} />
          </div>
          <div className="pt-1.5 text-center text-[13px]" style={{ color: c.soft }}>{toArabicDigits(info.page)}</div>
        </footer>
      )}
    </div>
  );
}
