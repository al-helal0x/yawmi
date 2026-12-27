// Member 3 (round M) — the week review (/habits/review, design: Review).
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { toISODate } from '@/shared/lib/time';
import { useUpsertRow } from '@/shared/lib/useTable';
import { Spinner } from '@/shared/ui';
import { ErrorNote, cardClass } from '../ideas/ui';
import { entryFor, useJournal, useSaveJournal } from '../journal/hooks';
import { useHabitsData } from './data';
import HabitForm from './HabitForm';
import { weekReview } from './insightsLogic';
import { loweredHabit, moodWrite } from './insightsView';
import { strings } from './strings';
import { weekDays, weekLabel } from './week';

const s = strings.review;
const RADIUS = 34;
const CIRCLE = 2 * Math.PI * RADIUS;

export default function ReviewPage() {
  const { habits, logs, weekStart, loading, error } = useHabitsData();
  const journal = useJournal();
  const saveMood = useSaveJournal();
  const saveHabit = useUpsertRow('habits');
  const [editing, setEditing] = useState<string | null>(null);

  const todayISO = toISODate(new Date());
  const view = weekReview(habits, logs, todayISO, weekStart);
  const entry = entryFor(journal.data ?? [], todayISO);
  const byId = (id: string) => habits.find((h) => h.id === id);
  const weak = view.weak ? byId(view.weak.id) : undefined;
  const edited = editing ? byId(editing) : undefined;

  const lower = (n: number) => {
    if (weak && window.confirm(s.confirmLower(weak.title, n))) saveHabit.mutate(loweredHabit(weak, n));
  };

  return (
    <div className="mx-auto max-w-md space-y-2.5">
      <div className="flex items-center justify-between">
        <h1 className="text-[22px] font-bold">{s.title}</h1>
        <Link to="/habits" className="flex min-h-11 items-center rounded-xl bg-surface px-3.5 text-sm">{s.later}</Link>
      </div>
      <ErrorNote error={error ?? journal.error ?? saveMood.error ?? saveHabit.error} />
      {loading ? <Spinner /> : (
        <>
          <div className="flex items-center gap-3.5 rounded-2xl bg-brand p-4 text-white">
            <div className="relative h-20 w-20 shrink-0">
              <svg viewBox="0 0 80 80" className="h-full w-full -rotate-90" aria-hidden>
                <circle cx="40" cy="40" r={RADIUS} fill="none" strokeWidth="10" className="stroke-brand-mid" />
                <circle cx="40" cy="40" r={RADIUS} fill="none" strokeWidth="10" className="stroke-warn"
                  strokeDasharray={`${(CIRCLE * (view.pct ?? 0)) / 100} ${CIRCLE}`} />
              </svg>
              <span className="absolute inset-0 flex items-center justify-center font-bold">{strings.percent(view.pct)}</span>
            </div>
            <div>
              <div className="text-xs">{weekLabel(weekDays(new Date(`${view.from}T00:00:00`), weekStart))}</div>
              <div className="text-[17px] font-bold">{s.total(view.done, view.expected)}</div>
            </div>
          </div>

          {view.good.length > 0 && (
            <div className={`${cardClass} p-3.5`}>
              <h2 className="mb-2 text-[15px] font-bold">{s.good}</h2>
              {view.good.map((r) => (
                <div key={r.id} className="flex min-h-8 items-center justify-between gap-2">
                  <span>{byId(r.id)?.title}</span>
                  <b className="shrink-0">{s.ofCount(r.done, r.expected)}</b>
                </div>
              ))}
            </div>
          )}

          {view.weak && weak && (
            <div className={`${cardClass} space-y-2 p-3.5`}>
              <h2 className="text-[15px] font-bold">{s.weak}</h2>
              <div className="flex items-center justify-between gap-2">
                <span>{weak.title}</span>
                <b className="shrink-0">{s.ofCount(view.weak.done, view.weak.expected)}</b>
              </div>
              <div className="flex gap-2">
                <button type="button" className="min-h-11 flex-1 rounded-xl border border-line px-2 text-sm" onClick={() => setEditing(weak.id)}>{s.move}</button>
                {view.weak.lower_to !== null && (
                  <button type="button" className="min-h-11 flex-1 rounded-xl border border-line px-2 text-sm disabled:opacity-50"
                    disabled={saveHabit.isPending} onClick={() => lower(view.weak!.lower_to!)}>{s.lower(view.weak.lower_to)}</button>
                )}
              </div>
            </div>
          )}

          <div className={`${cardClass} p-3.5`}>
            <h2 className="mb-2 text-[15px] font-bold">{s.how}</h2>
            <div className="flex gap-1.5">
              {s.moods.map((m) => {
                const on = entry?.mood === m.mood;
                return (
                  <button key={m.mood} type="button" aria-pressed={on} disabled={journal.isLoading || Boolean(journal.error) || saveMood.isPending}
                    onClick={() => saveMood.mutate(moodWrite(entry, todayISO, m.mood))}
                    className={`min-h-11 flex-1 rounded-xl text-sm ${on ? 'border-2 border-brand bg-brand-light font-semibold' : 'border border-line bg-surface'}`}>
                    {m.label}
                  </button>
                );
              })}
            </div>
          </div>

          <Link to="/habits" className="flex min-h-11 w-full items-center justify-center rounded-xl bg-brand text-sm font-medium text-white">{s.finish}</Link>
        </>
      )}
      {edited && <HabitForm habit={edited} habits={habits} onClose={() => setEditing(null)} />}
    </div>
  );
}
