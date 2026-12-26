// Member 3 (phase 4, round H) — «تفاصيل السورة» (/quran/surah/:n). Numbers and surah names only.
import { useId, useMemo, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { EmptyState, Spinner } from '@/shared/ui';
import { SURAH_NAMES } from '@/shared/quran/data';
import { toISODate } from '@/shared/lib/time';
import { useRows, useSoftDelete } from '@/shared/lib/useTable';
import { useUserSettings } from '@/features/settings/useSettings';
import { firstPageOfSurah } from '../reader/pages';
import { ratingOf } from './addMemorized';
import { BAND_NAME, BAND_STYLE } from './bands';
import { strings as s } from './strings';
import { barParts, daysBetween, juzSpan } from './surahBars';
import { cardClass } from '../../ideas/ui';
import { parseSurah, surahDetail, type SegmentDetail } from './surahDetail';

const LINK = 'inline-flex min-h-11 items-center rounded-xl px-3 text-[13px] font-medium';
const back = <Link to="/quran" className={`${LINK} text-muted`}>{s.backToLibrary}</Link>;

function Header({ title, aside }: { title: string; aside?: string }) {
  return (
    <header className="flex items-center justify-between gap-2">
      <h1 className="text-[22px] font-bold">{title}</h1>
      {aside && <span className="text-[13px] text-muted">{aside}</span>}
    </header>
  );
}

function SegmentCard({ detail, today, onDelete }: { detail: SegmentDetail; today: string; onDelete: () => void }) {
  const { row, band, lastTested, errorAyat } = detail;
  const [open, setOpen] = useState(false);
  const panelId = useId();
  const when = lastTested ? s.lastTestedAgo(daysBetween(lastTested, today)) : s.notTested;
  return (
    <div className={cardClass}>
      <button type="button" onClick={() => setOpen((v) => !v)} aria-expanded={open} aria-controls={panelId} className="flex w-full items-center gap-2 px-4 py-3.5 text-start">
        <span aria-hidden className={`w-2.5 shrink-0 self-stretch rounded-full ${BAND_STYLE[band]}`} />
        <span className="min-w-0 flex-1">
          <span className="block text-[15px] font-bold">{s.segAyat(row.ayah_from, row.ayah_to)}</span>
          <span className="block text-[13px] text-muted">{errorAyat.length > 0 ? `${when} · ${s.errorAyat(errorAyat.join(' و'))}` : when}</span>
        </span>
        <span className="shrink-0 text-xs text-muted">{BAND_NAME[band]}</span>
      </button>
      {open && (
        <div id={panelId} className="border-t border-track px-4 py-2">
          <p className="text-[13px] text-muted">
            {s.segPage(row.page)} · {s.halves(row.halves)} · {s.segRating(ratingOf(row.rating10))}
            {row.is_new && <span className="ms-2 rounded-full bg-fill px-2 py-0.5 text-xs">{s.newBadge}</span>}
          </p>
          <div className="flex justify-between">
            <Link to={`/quran/read?page=${row.page}`} className="inline-flex min-h-11 items-center text-[13px] text-brand">{s.openSegment}</Link>
            <button type="button" className="min-h-11 px-2 text-[13px] text-muted underline" onClick={onDelete}>{s.del}</button>
          </div>
        </div>
      )}
    </div>
  );
}

export default function QuranSurahPage() {
  const surah = parseSurah(useParams().n);
  if (surah === null) {
    return <div className="mx-auto max-w-3xl space-y-3"><Header title={s.title} /><div className={cardClass}><EmptyState title={s.surahUnknown} /></div>{back}</div>;
  }
  return <Detail surah={surah} />;
}

function Detail({ surah }: { surah: number }) {
  const segs = useRows('quran_segments');
  const tests = useRows('quran_tests');
  const { settings, isLoading } = useUserSettings();
  const del = useSoftDelete('quran_segments');
  const today = toISODate(new Date());
  const d = useMemo(() => surahDetail(surah, segs.data ?? [], tests.data ?? [], today, settings.quran), [surah, segs.data, tests.data, today, settings.quran]);
  const loading = segs.isLoading || tests.isLoading || isLoading;
  const span = juzSpan(d.segments);

  // Phone: the column fills the screen so the recite button sits low; 10.6rem = shell padding + section tabs.
  return (
    <div className="mx-auto flex min-h-[calc(100dvh-10.6rem)] max-w-3xl flex-col gap-3 md:min-h-0">
      <Header title={s.surahTitle(SURAH_NAMES[surah - 1])} aside={span ? (span[0] === span[1] ? s.juzOne(span[0]) : s.juzRange(span[0], span[1])) : undefined} />
      {!loading && d.band && (
        <div role="img" aria-label={BAND_NAME[d.band]} className="flex h-2.5 overflow-hidden rounded-full bg-track">
          {barParts(d.segments).map((part) => <span key={part.band} className={BAND_STYLE[part.band]} style={{ flex: part.halves }} />)}
        </div>
      )}
      {loading ? <Spinner /> : d.segments.length === 0 ? <div className={cardClass}><EmptyState title={s.surahEmpty} /></div> : (
        <ul className="space-y-3">
          {d.segments.map((detail) => (
            <li key={detail.row.id}>
              <SegmentCard detail={detail} today={today} onDelete={() => { if (window.confirm(s.confirmDelete)) del.mutate(detail.row.id); }} />
            </li>
          ))}
        </ul>
      )}
      <div className="flex flex-wrap justify-between gap-2">
        <Link to={`/quran/read?page=${firstPageOfSurah(surah)}`} className={`${LINK} text-brand`}>{s.openInMushaf}</Link>
        {back}
      </div>
      {d.segments.length > 0 && <Link to={`/quran/today?surah=${surah}`} className="mt-auto flex min-h-[52px] items-center justify-center rounded-xl bg-brand px-4 text-[15px] font-bold text-white">{s.reciteSurah}</Link>}
    </div>
  );
}
