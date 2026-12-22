// OWNER: Member 2 — «مهام هذه الفترة» inside the now-and-next card and the «قادم» list. Read-only: a task never moves a block or writes an event.
import { useMemo } from 'react';
import { useRows } from '@/shared/lib/useTable';
import { FIELD as T } from '../strings.field';
import type { UseDay } from '../hooks';
import { buildFieldItems } from './fieldItems';
import { tasksForMoment } from './fieldLogic';
import { momentCandidates, upcomingTasks } from './upcomingTasks';
import { formatClock } from '../format';
import { WEEKDAY_AR } from '../format';
import { isoDow } from '@/shared/lib/time';

export function MomentTasks({ todayISO, day, now }: { todayISO: string; day: UseDay; now: Date }) {
  const ideas = useRows('ideas').data ?? [];
  const events = useRows('events').data ?? [];
  const shown = useMemo(() => {
    const b = buildFieldItems({ todayISO, today: { dateISO: todayISO, day, prayer: day.prayer }, yesterday: null, events, sleepLogs: [] });
    const ends: Partial<Record<string, number>> = {};
    for (const d of b.details.values()) {
      if (d.type === 'prayer') ends[d.prayer] = Math.round((new Date(d.event?.actual_end_at ?? d.plannedEnd).getTime() - b.todayMidnight.getTime()) / 60000);
    }
    const nowMin = Math.round((now.getTime() - b.todayMidnight.getTime()) / 60000);
    const r = tasksForMoment(nowMin, ends, momentCandidates(ideas, todayISO));
    return { rows: r.ids.map((id) => ideas.find((i) => i.id === id)).filter((i): i is NonNullable<typeof i> => !!i), more: r.more };
  }, [todayISO, day, events, ideas, now]);
  if (shown.rows.length === 0) return null;
  return (
    <div className="mt-2 space-y-1 border-t border-slate-100 pt-2">
      <div className="text-sm font-medium">{T.tasks.moment}</div>
      <ul className="space-y-0.5 text-sm">
        {shown.rows.map((i) => <li key={i.id}>{i.title}{i.group_name ? <span className="text-xs text-muted"> · {i.group_name}</span> : null}</li>)}
      </ul>
      {shown.more > 0 && <div className="text-xs text-muted">{T.tasks.more(shown.more)}</div>}
    </div>
  );
}

export function UpcomingTasks({ todayISO, now }: { todayISO: string; now: Date }) {
  const ideas = useRows('ideas').data ?? [];
  const rows = useMemo(() => upcomingTasks(ideas, todayISO, now), [ideas, todayISO, now]);
  if (rows.length === 0) return null;
  const when = (r: (typeof rows)[number]) => {
    const i = r.idea;
    const day = r.date === todayISO ? '' : `${WEEKDAY_AR[isoDow(new Date(`${r.date}T12:00:00`))]} ${r.date.slice(5)} · `;
    if (!i.remind_date && i.remind_at) return `${day}${formatClock(new Date(i.remind_at))}`;
    if (i.remind_prayer) return `${day}${T.tasks.afterPrayer(T.prayer.prayerName[i.remind_prayer] ?? '', i.remind_offset_min ?? 0)}`;
    return `${day}${T.tasks.dateOnly}`;
  };
  return (
    <section aria-label={T.tasks.upcoming} className="space-y-1 rounded-xl bg-white p-3 shadow-sm">
      <h2 className="text-sm font-bold">{T.tasks.upcoming}</h2>
      <ul className="space-y-0.5 text-sm">
        {rows.slice(0, 8).map((r) => <li key={r.idea.id} className="flex justify-between gap-2"><span>{r.idea.title}</span><span className="text-xs text-muted">{when(r)}</span></li>)}
      </ul>
      {rows.length > 8 && <div className="text-xs text-muted">{T.tasks.more(rows.length - 8)}</div>}
    </section>
  );
}
