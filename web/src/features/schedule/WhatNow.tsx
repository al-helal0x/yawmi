// OWNER: Member 2 — «ماذا أفعل في N دقيقة؟» in a free moment (contracts/today_v2.md §1 and §5).
import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { dayTasks, freeOptions } from '@/features/today';
import { useWard } from '@/features/quran/ward/useWard';
import { Button } from '@/shared/ui';
import { useRows } from '@/shared/lib/useTable';
import type { Gap, Suggestion } from '@/shared/types/engine';
import { freeMinutes, timerInput } from './dayFree';
import type { TimerApi } from './timer/useTimer';
import { WHAT_NOW as S } from './strings.dayFree';

export default function WhatNow({ todayISO, gaps, marginPct, now, suggest, timer }: {
  todayISO: string; gaps: Gap[]; marginPct: number; now: Date; suggest: (minutes: number) => Suggestion[]; timer: TimerApi;
}) {
  const ideas = useRows('ideas');
  const ward = useWard(todayISO);
  const navigate = useNavigate();
  const [open, setOpen] = useState(false);
  const minutes = freeMinutes(gaps, now, marginPct);
  if (minutes === null) return null;

  if (!open) return <Button variant="ghost" className="border border-brand/30" onClick={() => setOpen(true)}>{S.open(minutes)}</Button>;

  const tasks = dayTasks(ideas.data ?? [], todayISO);
  const gapSuggestions = suggest(minutes);
  const options = freeOptions({
    minutes, today: tasks.today, tomorrow: tasks.tomorrow,
    quranRemaining: ward.enabled ? Math.max(0, ward.counts.total - ward.counts.done) : 0,
    gapSuggestions,
  });

  return (
    <div role="group" aria-label={S.title} className="space-y-2 rounded-xl border border-brand/30 p-3">
      <div className="flex items-center justify-between gap-2">
        <div className="text-sm font-medium">{S.title}</div>
        <Button variant="ghost" className="!px-2 !py-0.5 !text-xs" onClick={() => setOpen(false)}>{S.close}</Button>
      </div>
      {timer.session && <p className="text-xs text-muted">{S.running}</p>}
      <ul className="space-y-1">
        {options.map((o, i) => (
          <li key={`${o.kind}-${o.id ?? i}`}>
            <Button variant="ghost" className="w-full border border-slate-200 !py-1 text-start"
              disabled={(o.kind === 'task' || o.kind === 'goal') && !!timer.session}
              onClick={() => {
                if (o.kind === 'quran') navigate('/quran/today');
                else if (o.kind !== 'rest') timer.start(timerInput({ kind: o.kind, id: o.id, title: o.title }, minutes, gapSuggestions));
                setOpen(false);
              }}>
              {o.kind === 'quran' ? S.quran : o.kind === 'rest' ? S.rest : o.title}
            </Button>
          </li>
        ))}
      </ul>
    </div>
  );
}
