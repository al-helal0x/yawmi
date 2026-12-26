// Member 3 (phase 4, round H) — /quran/read: the index, or one mushaf page (?page=N). Flowing text, not the printed lines.
import { useEffect, useRef, useState, type FormEvent } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router-dom';
import { Button, Card, Input, PageHeader } from '@/shared/ui';
import { SURAH_NAMES } from '@/shared/quran/data';
import { PAGE_COUNT, firstPageOfJuz, firstPageOfSurah, pageInfo, parsePage, toArabicDigits, type PageInfo } from './pages';
import { FONT_SIZES, darkMode, fontStep, lastPage, saveDarkMode, saveFontStep, saveLastPage } from './prefs';
import { loadAyat } from './quranText';
import { strings as s } from './strings';

const LINK = 'inline-flex min-h-11 items-center rounded-xl px-3 text-sm font-medium';
const pageTo = (n: number) => `/quran/read?page=${n}`;

export default function QuranReaderPage() {
  const [params] = useSearchParams();
  const page = parsePage(params.get('page'));
  const info = page === null ? null : pageInfo(page);
  return (
    <div className="mx-auto max-w-3xl space-y-4">
      <PageHeader title={s.title} actions={<>
        {info && <Link to="/quran/read" className={`${LINK} text-brand`}>{s.index}</Link>}
        <Link to="/quran/read/about" className={`${LINK} text-muted`}>{s.about}</Link>
      </>} />
      {info ? <PageView info={info} /> : <IndexView />}
    </div>
  );
}

function IndexView() {
  const navigate = useNavigate();
  const [tab, setTab] = useState<'surahs' | 'juzs'>('surahs');
  const [raw, setRaw] = useState('');
  const [bad, setBad] = useState(false);
  const resume = lastPage();

  const onGo = (e: FormEvent) => {
    e.preventDefault();
    const n = parsePage(raw);
    if (n === null) setBad(true);
    else navigate(pageTo(n));
  };
  const entries = tab === 'surahs'
    ? SURAH_NAMES.map((name, i) => ({ n: i + 1, label: name, page: firstPageOfSurah(i + 1) ?? 1 }))
    : Array.from({ length: 30 }, (_, i) => ({ n: i + 1, label: s.juz(i + 1), page: firstPageOfJuz(i + 1) ?? 1 }));

  return (
    <>
      {resume !== null && <Link to={pageTo(resume)} className="flex min-h-11 items-center justify-center rounded-xl bg-brand px-4 py-2 text-sm font-medium text-white">{s.resume(resume)}</Link>}
      <Card className="space-y-2">
        <form className="flex items-end gap-2" onSubmit={onGo}>
          <div className="grow"><Input label={s.goLabel} dir="ltr" inputMode="numeric" value={raw} onChange={(e) => { setRaw(e.target.value); setBad(false); }} /></div>
          <Button type="submit" className="min-h-11">{s.go}</Button>
        </form>
        {bad && <div className="text-xs text-muted" role="status">{s.goInvalid}</div>}
      </Card>
      <Card className="space-y-3">
        <div className="flex gap-2" role="group" aria-label={s.index}>
          {(['surahs', 'juzs'] as const).map((t) => (
            <Button key={t} variant={tab === t ? 'primary' : 'ghost'} aria-pressed={tab === t} className="min-h-11" onClick={() => setTab(t)}>{s[t]}</Button>
          ))}
        </div>
        <ol className="grid gap-x-4 sm:grid-cols-2 md:grid-cols-3">
          {entries.map((e) => (
            <li key={e.n} className="border-b border-slate-100">
              <Link to={pageTo(e.page)} className="flex min-h-11 items-center justify-between gap-2 text-sm hover:text-brand">
                <span>{tab === 'surahs' ? `${e.n}. ${e.label}` : e.label}</span>
                <span className="text-xs text-muted">{s.page(e.page)}</span>
              </Link>
            </li>
          ))}
        </ol>
      </Card>
    </>
  );
}

type Load = { key: string; texts: string[][] | null };

function PageView({ info }: { info: PageInfo }) {
  const [step, setStep] = useState(fontStep);
  const [dark, setDark] = useState(darkMode);
  const [attempt, setAttempt] = useState(0);
  const [load, setLoad] = useState<Load>({ key: '', texts: null });
  const top = useRef<HTMLDivElement>(null);
  const key = `${info.page}/${attempt}`;
  // a result belonging to another page is never shown under this page's header
  const loading = load.key !== key;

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
    top.current?.scrollIntoView({ block: 'start' });
  }, [info.page]);

  const resize = (d: number) => { const n = step + d; setStep(n); saveFontStep(n); };
  const toggleDark = () => { setDark(!dark); saveDarkMode(!dark); };
  const tool = `min-h-11 min-w-11 rounded-xl border px-3 text-sm disabled:opacity-40 ${dark ? 'border-slate-700' : 'border-slate-200'}`;
  const soft = dark ? 'text-slate-400' : 'text-muted';

  return (
    <div ref={top} className={`rounded-xl border p-4 shadow-sm ${dark ? 'border-slate-800 bg-slate-900 text-slate-100' : 'border-slate-100 bg-surface text-ink'}`}>
      <div className="flex flex-wrap items-center justify-end gap-2">
        <button type="button" className={tool} aria-label={s.smaller} disabled={step === 0} onClick={() => resize(-1)}>أ−</button>
        <button type="button" className={tool} aria-label={s.larger} disabled={step === FONT_SIZES.length - 1} onClick={() => resize(1)}>أ+</button>
        <button type="button" className={tool} aria-pressed={dark} onClick={toggleDark}>{s.dark}</button>
      </div>

      <div className={`mt-3 flex items-center justify-between gap-2 border-b pb-2 text-sm ${soft} ${dark ? 'border-slate-700' : 'border-slate-200'}`}>
        <span>{info.groups.map((g) => s.surah(SURAH_NAMES[g.surah - 1])).join('، ')}</span>
        <span className="shrink-0">{info.juzFrom === info.juzTo ? s.juz(info.juzFrom) : s.juzRange(info.juzFrom, info.juzTo)}</span>
      </div>

      {loading ? (
        <div className={`py-10 text-center text-sm ${soft}`} role="status">{s.loading}</div>
      ) : load.texts === null ? (
        <div className="space-y-3 py-8 text-center">
          <p className="text-sm" role="status">{s.unavailable}</p>
          <ul className={`text-sm ${soft}`}>
            {info.groups.map((g) => <li key={g.surah}>{s.surah(SURAH_NAMES[g.surah - 1])}: {s.ayahRange(g.from, g.to)}</li>)}
          </ul>
          <button type="button" className={tool} onClick={() => setAttempt(attempt + 1)}>{s.retry}</button>
        </div>
      ) : (
        info.groups.map((g, i) => (
          <section key={g.surah} aria-label={s.surah(SURAH_NAMES[g.surah - 1])}>
            {g.from === 1 && <h2 className={`mt-4 rounded-xl border py-2 text-center text-base font-bold ${dark ? 'border-slate-700' : 'border-slate-200'}`}>{s.surah(SURAH_NAMES[g.surah - 1])}</h2>}
            <p lang="ar" dir="rtl" className="py-3 text-justify leading-[2.4]" style={{ fontFamily: 'AmiriQuran, serif', fontSize: FONT_SIZES[step] }}>
              {load.texts?.[i]?.map((text, k) => (
                <span key={g.from + k}>
                  {text}
                  {' '}
                  <span className={dark ? 'text-teal-300' : 'text-brand'}>{'\u06DD'}{toArabicDigits(g.from + k)}</span>
                  {' '}
                </span>
              ))}
            </p>
          </section>
        ))
      )}

      <nav className={`flex items-center justify-between gap-2 border-t pt-3 ${dark ? 'border-slate-700' : 'border-slate-200'}`}>
        {info.page > 1 ? <Link to={pageTo(info.page - 1)} className={`${tool} inline-flex items-center`}>{s.prev}</Link> : <span />}
        <span className={`text-sm ${soft}`}>{s.page(info.page)}</span>
        {info.page < PAGE_COUNT ? <Link to={pageTo(info.page + 1)} className={`${tool} inline-flex items-center`}>{s.next}</Link> : <span />}
      </nav>
    </div>
  );
}
