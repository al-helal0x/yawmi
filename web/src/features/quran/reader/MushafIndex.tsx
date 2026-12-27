// Member 3 (round N) — the mushaf index (contracts/mushaf.md §5, design/screens/quran/index.png).
import { useState, type FormEvent, type ReactNode } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { SURAH_NAMES } from '@/shared/quran/data';
import { AYAH_COUNTS } from '@/shared/quran/surahMeta';
import { search, toggle, type Bookmark } from './mushaf';
import { firstPageOfJuz, firstPageOfSurah, pageInfo, pageOfAyah, toArabicDigits } from './pages';
import { bookmarks, lastPage, saveBookmarks } from './prefs';
import './font.css';
import { strings as s } from './strings';

const TABS = ['surahs', 'juzs', 'marks'] as const;
type Tab = (typeof TABS)[number];

const pageTo = (n: number) => `/quran/read?page=${n}`;
const ROW = 'flex min-h-[52px] flex-1 items-center gap-3 py-1';

function Row({ to, badge, title, meta, quranFont, children }: { to: string; badge: number; title: string; meta: string; quranFont?: boolean; children?: ReactNode }) {
  return (
    <li className="flex items-center gap-2 border-b border-track">
      <Link to={to} className={ROW}>
        <span className="flex h-[34px] w-[34px] shrink-0 items-center justify-center rounded-[10px] bg-brand-light text-[13px] text-brand">{toArabicDigits(badge)}</span>
        <span className={`flex-1 ${quranFont ? 'text-xl leading-[2]' : ''}`} style={quranFont ? { fontFamily: 'AmiriQuran, serif' } : undefined}>{title}</span>
        <span className="shrink-0 text-xs text-muted">{meta}</span>
      </Link>
      {children}
    </li>
  );
}

const List = ({ children }: { children: ReactNode }) => <ol className="rounded-2xl bg-surface px-3.5 py-1">{children}</ol>;

function SurahRow({ surah }: { surah: number }) {
  const page = firstPageOfSurah(surah) ?? 1;
  const count = AYAH_COUNTS[surah - 1];
  return <Row to={pageTo(page)} badge={surah} title={SURAH_NAMES[surah - 1]} quranFont meta={`${s.ayahCount(count, toArabicDigits(count))} · ${s.pageShort(toArabicDigits(page))}`} />;
}

export default function MushafIndex() {
  const navigate = useNavigate();
  const [tab, setTab] = useState<Tab>('surahs');
  const [query, setQuery] = useState('');
  const [marks, setMarks] = useState<Bookmark[]>(bookmarks);
  const resume = lastPage();
  const resumeSurah = resume === null ? null : pageInfo(resume)?.groups[0].surah ?? null;
  const searching = query.trim() !== '';
  const found = search(query, SURAH_NAMES);

  const onSubmit = (e: FormEvent) => {
    e.preventDefault();
    if (found.page !== null) navigate(pageTo(found.page));
  };
  const remove = (m: Bookmark) => {
    const next = toggle(marks, m.surah, m.ayah, m.at);
    setMarks(next);
    saveBookmarks(next);
  };

  return (
    <div className="mx-auto max-w-xl space-y-3">
      <div className="flex items-center gap-2">
        <Link to="/quran" aria-label={s.goBack} className="inline-flex h-11 w-11 items-center justify-center rounded-xl bg-fill">›</Link>
        <h1 className="flex-1 text-[22px] font-bold">{s.title}</h1>
        <Link to="/quran/read/about" className="inline-flex min-h-11 items-center px-2 text-sm text-muted">{s.about}</Link>
      </div>

      {resume !== null && resumeSurah !== null && (
        <div className="rounded-2xl bg-brand p-4 text-white">
          <div className="text-xs">{s.resumeTitle}</div>
          <div className="text-lg font-bold">{`${s.surah(SURAH_NAMES[resumeSurah - 1])} · ${s.pageLabel(toArabicDigits(resume))}`}</div>
          <Link to={pageTo(resume)} className="mt-2 flex min-h-11 items-center justify-center rounded-xl bg-surface text-sm font-semibold text-brand">{s.resume}</Link>
        </div>
      )}

      <form onSubmit={onSubmit} role="search">
        <input type="search" enterKeyHint="search" value={query} onChange={(e) => setQuery(e.target.value)} placeholder={s.searchHint} aria-label={s.searchHint}
          className="min-h-[46px] w-full rounded-xl border border-line bg-surface px-3 text-sm" />
      </form>

      {searching ? (
        found.page === null && found.surahs.length === 0 ? (
          <p className="py-6 text-center text-sm text-muted" role="status">{s.noResults}</p>
        ) : (
          <List>
            {found.page !== null && (
              <li className="border-b border-track">
                <Link to={pageTo(found.page)} className={`${ROW} text-brand`}>{s.goToPage(toArabicDigits(found.page))}</Link>
              </li>
            )}
            {found.surahs.map((n) => <SurahRow key={n} surah={n} />)}
          </List>
        )
      ) : (
        <>
          <div className="flex gap-1 rounded-xl bg-track p-1" role="group" aria-label={s.index}>
            {TABS.map((t) => (
              <button key={t} type="button" aria-pressed={tab === t} onClick={() => setTab(t)}
                className={`min-h-11 flex-1 rounded-lg text-sm ${tab === t ? 'bg-surface font-semibold' : ''}`}>{s[t]}</button>
            ))}
          </div>

          {tab === 'surahs' && <List>{SURAH_NAMES.map((_, i) => <SurahRow key={i} surah={i + 1} />)}</List>}

          {tab === 'juzs' && (
            <List>
              {Array.from({ length: 30 }, (_, i) => {
                const page = firstPageOfJuz(i + 1) ?? 1;
                return <Row key={i} to={pageTo(page)} badge={i + 1} title={s.juzLabel(toArabicDigits(i + 1))} meta={s.pageShort(toArabicDigits(page))} />;
              })}
            </List>
          )}

          {tab === 'marks' && (marks.length === 0 ? (
            <p className="py-6 text-center text-sm text-muted">{s.noMarks}</p>
          ) : (
            <List>
              {marks.map((m) => {
                const page = pageOfAyah(m.surah, m.ayah);
                if (page === null) return null;
                const name = s.surah(SURAH_NAMES[m.surah - 1]);
                const ayah = s.ayahLabel(toArabicDigits(m.ayah));
                return (
                  <Row key={`${m.surah}:${m.ayah}`} to={pageTo(page)} badge={m.surah} title={`${name} · ${ayah}`} meta={s.pageShort(toArabicDigits(page))}>
                    <button type="button" className="min-h-11 min-w-11 rounded-xl text-sm text-muted" aria-label={s.removeMark(name, ayah)} onClick={() => remove(m)}>{s.remove}</button>
                  </Row>
                );
              })}
            </List>
          ))}
        </>
      )}
    </div>
  );
}
