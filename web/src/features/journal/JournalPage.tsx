// Member 3 — monthly calendar + journal editor.
import { useEffect, useMemo, useRef, useState } from 'react';
import { addMonths, eachDayOfInterval, endOfMonth, format, startOfMonth } from 'date-fns';
import { ar } from 'date-fns/locale';
import { ChevronLeft, ChevronRight } from 'lucide-react';
import { toISODate } from '@/shared/lib/time';
import { useRows } from '@/shared/lib/useTable';
import { Button, EmptyState, Spinner } from '@/shared/ui';
import JournalEditor from './JournalEditor';
import { entryFor, useJournal } from './hooks';
import { ErrorNote, cardClass } from '../ideas/ui';
import { useOpenOnNew } from '../ideas/openOnNew';
import { strings as s } from './strings';

const MOOD_DOT = ['', 'bg-red-500', 'bg-orange-400', 'bg-slate-400', 'bg-lime-500', 'bg-green-600'];
// ISO dow (1=Mon..7=Sun) column order for the header, derived from week start
const DOW_LABEL: Record<number, string> = { 1: s.weekdays[0], 2: s.weekdays[1], 3: s.weekdays[2], 4: s.weekdays[3], 5: s.weekdays[4], 6: s.weekdays[5], 7: s.weekdays[6] };

export default function JournalPage() {
  const { data: entries = [], isLoading, error } = useJournal();
  const { data: settings = [] } = useRows('user_settings');
  const weekStart = settings[0]?.week_start_day && settings[0].week_start_day >= 1 && settings[0].week_start_day <= 7 ? settings[0].week_start_day : 6;
  const todayISO = toISODate(new Date());
  const [month, setMonth] = useState(() => startOfMonth(new Date()));
  const [selected, setSelected] = useState<string>(todayISO);
  // «يومية»: today's editor, with the cursor in its text once it is on screen
  const editorRef = useRef<HTMLDivElement>(null);
  const [focusRequest, setFocusRequest] = useState(false);
  useOpenOnNew(() => { setMonth(startOfMonth(new Date())); setSelected(todayISO); setFocusRequest(true); });
  useEffect(() => {
    const text = editorRef.current?.querySelector('textarea');
    if (!focusRequest || !text) return;
    text.focus();
    text.scrollIntoView({ block: 'center' });
    setFocusRequest(false);
  }, [focusRequest, isLoading, selected]);

  const days = useMemo(() => eachDayOfInterval({ start: startOfMonth(month), end: endOfMonth(month) }), [month]);
  const isoDow = (d: Date) => ((d.getDay() + 6) % 7) + 1;
  const lead = (isoDow(days[0]) - weekStart + 7) % 7;
  const headers = Array.from({ length: 7 }, (_, i) => DOW_LABEL[((weekStart - 1 + i) % 7) + 1]);
  const byDate = useMemo(() => new Map(entries.filter((e) => !e.deleted_at).map((e) => [e.entry_date, e])), [entries]);
  const current = entryFor(entries, selected);
  const recent = useMemo(() => [...byDate.values()].sort((a, b) => b.entry_date.localeCompare(a.entry_date)).slice(0, 8), [byDate]);

  return (
    <div className="mx-auto max-w-4xl space-y-3">
      <ErrorNote error={error} />
      {isLoading ? <Spinner /> : (
        <div className="grid gap-2 md:grid-cols-2">
          <div className={`${cardClass} p-3`}>
            <div className="mb-3 flex items-center justify-between">
              <button type="button" aria-label={s.prevMonth} onClick={() => setMonth(addMonths(month, -1))} className="flex h-11 w-11 items-center justify-center rounded-xl hover:bg-fill"><ChevronRight size={20} /></button>
              <div className="flex items-center gap-1">
                <div className="text-[15px] font-bold">{format(month, 'LLLL yyyy', { locale: ar })}</div>
                <Button variant="ghost" className="min-h-11" onClick={() => { setMonth(startOfMonth(new Date())); setSelected(todayISO); }}>{s.today}</Button>
              </div>
              <button type="button" aria-label={s.nextMonth} onClick={() => setMonth(addMonths(month, 1))} className="flex h-11 w-11 items-center justify-center rounded-xl hover:bg-fill"><ChevronLeft size={20} /></button>
            </div>
            <div className="grid grid-cols-7 gap-1 text-center text-xs text-muted">{headers.map((h) => <div key={h}>{h}</div>)}</div>
            <div className="mt-1 grid grid-cols-7 gap-1">
              {Array.from({ length: lead }, (_, i) => <div key={`e${i}`} />)}
              {days.map((d) => {
                const iso = toISODate(d);
                const e = byDate.get(iso);
                const sel = iso === selected;
                return (
                  <button key={iso} type="button" onClick={() => setSelected(iso)} aria-pressed={sel} aria-label={`${iso}${e ? ` — ${s.hasEntry}` : ''}`}
                    className={`relative flex h-11 flex-col items-center justify-center rounded-xl border text-sm transition ${sel ? 'border-brand bg-brand text-white' : iso === todayISO ? 'border-brand-mid' : 'border-transparent hover:bg-brand-light'}`}>
                    {d.getDate()}
                    {e && <span className={`absolute bottom-1 h-1.5 w-1.5 rounded-full ${e.mood ? MOOD_DOT[e.mood] : 'bg-brand'} ${sel ? 'ring-1 ring-white' : ''}`} />}
                  </button>
                );
              })}
            </div>
          </div>
          <div ref={editorRef} className="grid">
            <div className={`${cardClass} p-3.5`}>
              {selected ? <JournalEditor key={selected} date={selected} entry={current} onClose={() => setSelected('')} /> : <EmptyState title={s.noEntry} hint={s.recentEmptyHint} />}
            </div>
          </div>
          <div className="md:col-span-2">
            <h3 className="mb-2 text-[15px] font-bold">{s.recent}</h3>
            {recent.length === 0 ? <div className={cardClass}><EmptyState title={s.recentEmpty} hint={s.recentEmptyHint} /></div> : (
              <ul className="grid gap-2 sm:grid-cols-2">
                {recent.map((e) => (
                  <li key={e.id}><button type="button" onClick={() => { setSelected(e.entry_date); setMonth(startOfMonth(new Date(`${e.entry_date}T12:00:00`))); }} className={`${cardClass} flex min-h-20 w-full flex-col justify-center px-3.5 py-2 text-start hover:bg-brand-light`}>
                    <div className="text-[15px] font-bold">{e.entry_date}</div><div className="line-clamp-2 text-[13px] text-muted">{e.body || '—'}</div>
                  </button></li>
                ))}
              </ul>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
