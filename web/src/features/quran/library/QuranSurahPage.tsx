// Member 3 (phase 4, round H) — «تفاصيل السورة» (/quran/surah/:n). Numbers and surah names only.
import { useMemo } from 'react';
import { Link, useParams } from 'react-router-dom';
import { Card, EmptyState, PageHeader, Spinner } from '@/shared/ui';
import { SURAH_NAMES } from '@/shared/quran/data';
import { toISODate } from '@/shared/lib/time';
import { useRows, useSoftDelete } from '@/shared/lib/useTable';
import { useUserSettings } from '@/features/settings/useSettings';
import { firstPageOfSurah } from '../reader/pages';
import { ratingOf } from './addMemorized';
import { BAND_NAME, BAND_STYLE } from './bands';
import { strings as s } from './strings';
import type { Band } from './strength';
import { parseSurah, surahDetail } from './surahDetail';

const LINK = 'inline-flex min-h-11 items-center rounded-xl px-4 text-sm font-medium';
const Badge = ({ band }: { band: Band }) => <span className={`shrink-0 rounded-full px-2 py-0.5 text-xs ${BAND_STYLE[band]}`}>{BAND_NAME[band]}</span>;
const back = <Link to="/quran" className={`${LINK} text-muted`}>{s.backToLibrary}</Link>;

export default function QuranSurahPage() {
  const surah = parseSurah(useParams().n);
  if (surah === null) {
    return <div className="mx-auto max-w-3xl space-y-4"><PageHeader title={s.title} actions={back} /><EmptyState title={s.surahUnknown} /></div>;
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

  return (
    <div className="mx-auto max-w-3xl space-y-4">
      <PageHeader title={s.surahTitle(SURAH_NAMES[surah - 1])} actions={back} />
      <div className="flex flex-wrap items-center gap-2">
        <Link to={`/quran/read?page=${firstPageOfSurah(surah)}`} className={`${LINK} border border-slate-200 text-brand`}>{s.openInMushaf}</Link>
        {d.segments.length > 0 && <Link to={`/quran/today?surah=${surah}`} className={`${LINK} bg-brand text-white`}>{s.reciteSurah}</Link>}
        {d.band && <Badge band={d.band} />}
      </div>
      {loading ? <Spinner /> : d.segments.length === 0 ? <EmptyState title={s.surahEmpty} /> : d.segments.map(({ row, band, lastTested, errorAyat }) => (
        <Card key={row.id} className="space-y-1 text-sm">
          <div className="flex items-center justify-between gap-2">
            <h2 className="font-medium">{s.segAyat(row.ayah_from, row.ayah_to)}</h2>
            <Badge band={band} />
          </div>
          <p className="text-muted">
            {s.segPage(row.page)} · {s.halves(row.halves)} · {s.segRating(ratingOf(row.rating10))}
            {row.is_new && <span className="mr-2 rounded-full bg-slate-100 px-2 py-0.5 text-xs">{s.newBadge}</span>}
          </p>
          <p>{lastTested ? s.lastTested(lastTested) : s.notTested}</p>
          {errorAyat.length > 0 && <p>{s.errorAyat(errorAyat.join('، '))}</p>}
          <div className="flex justify-between">
            <Link to={`/quran/read?page=${row.page}`} className="inline-flex min-h-11 items-center text-xs text-brand">{s.openSegment}</Link>
            <button type="button" className="min-h-11 px-2 text-xs text-red-600 hover:underline" onClick={() => { if (window.confirm(s.confirmDelete)) del.mutate(row.id); }}>{s.del}</button>
          </div>
        </Card>
      ))}
    </div>
  );
}
