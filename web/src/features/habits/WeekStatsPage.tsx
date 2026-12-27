// Member 3 (round M) — time of the week (/habits/week-stats, design: Stats). No rating, no better/worse arrow.
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { isoDow, toISODate } from '@/shared/lib/time';
import { useRows } from '@/shared/lib/useTable';
import { GoalDomainLabelAr, type GoalDomain } from '@/shared/types/enums';
import { Spinner } from '@/shared/ui';
import { ErrorNote, cardClass, fmtMinutes } from '../ideas/ui';
import { weekStats } from './insightsLogic';
import { hoursLabel, toStatActivity } from './insightsView';
import { strings } from './strings';
import { weekDays, weekLabel, weekStartOfSettings } from './week';

const s = strings.stats;
/** Design tokens only; more fields than colours start over. */
const COLORS = ['bg-brand', 'bg-brand-mid', 'bg-warn', 'bg-muted', 'bg-line'];
const atNoon = (iso: string): Date => new Date(`${iso}T12:00:00`);

export default function WeekStatsPage() {
  const activities = useRows('activities');
  const goals = useRows('goals');
  const settings = useRows('user_settings');
  const [back, setBack] = useState(0);

  const weekStart = weekStartOfSettings(settings.data?.[0]?.week_start_day);
  const now = new Date();
  const shown = toISODate(new Date(now.getFullYear(), now.getMonth(), now.getDate() - 7 * back));
  const rows = (activities.data ?? []).map(toStatActivity);
  const view = weekStats(rows, shown, weekStart);
  const days = weekDays(atNoon(shown), weekStart);
  const max = Math.max(1, ...view.days);

  const nameOf = (key: string): string => {
    const value = key.slice(key.indexOf(':') + 1);
    if (key.startsWith('domain:')) return GoalDomainLabelAr[value as GoalDomain] ?? value;
    return goals.data?.find((g) => g.id === value)?.title ?? s.unnamedGoal;
  };
  const colorOf = (key: string): string => COLORS[view.groups.findIndex((g) => g.key === key) % COLORS.length];
  const loading = activities.isLoading || goals.isLoading || settings.isLoading;
  const button = 'min-h-11 rounded-xl bg-surface px-3.5 text-sm disabled:opacity-30';

  return (
    <div className="mx-auto max-w-md space-y-2.5">
      <Link to="/habits" className="inline-flex min-h-11 items-center text-sm text-brand">← {strings.title}</Link>
      <div className="flex items-center justify-between">
        <h1 className="text-[22px] font-bold">{s.title}</h1>
        <div className="flex gap-1">
          <button type="button" className={button} onClick={() => setBack(back + 1)}>{strings.prev}</button>
          <button type="button" className={button} disabled={back === 0} onClick={() => setBack(back - 1)}>{strings.next}</button>
        </div>
      </div>
      <div className="text-xs text-muted">{weekLabel(days)}</div>
      <ErrorNote error={activities.error ?? goals.error ?? settings.error} />
      {loading ? <Spinner /> : (
        <>
          <div className={`${cardClass} p-3.5`}>
            <div className="text-xs text-muted">{s.total}</div>
            <div className="text-3xl font-bold">{fmtMinutes(view.total)}</div>
            <div className="text-xs text-brand">{s.previous(fmtMinutes(view.previous))}</div>
          </div>

          {view.total === 0 ? <div className={`${cardClass} p-3.5 text-muted`}>{s.none}</div> : (
            <>
              <div className={`${cardClass} p-3.5`}>
                <div className="mb-2 flex justify-between">
                  <h2 className="text-[15px] font-bold">{s.byDay}</h2>
                  <span className="text-xs text-muted">{s.hours}</span>
                </div>
                <div className="flex h-56 items-end gap-2">
                  {days.map((d, i) => {
                    // The same rule over one day's rows gives that day's fields.
                    const parts = weekStats(rows.filter((a) => a.local_date === d.iso), d.iso, weekStart).groups;
                    return (
                      <div key={d.iso} className="flex flex-1 flex-col items-center justify-end gap-0.5 text-[11px]">
                        <span>{hoursLabel(view.days[i])}</span>
                        {parts.map((g) => <div key={g.key} className={`w-full ${colorOf(g.key)}`} style={{ height: (170 * g.minutes) / max }} />)}
                        <span className="text-muted">{strings.routine.weekDay[d.dow]}</span>
                      </div>
                    );
                  })}
                </div>
              </div>

              <div className={`${cardClass} space-y-2 p-3.5`}>
                <h2 className="text-[15px] font-bold">{s.where}</h2>
                {view.groups.map((g) => (
                  <div key={g.key}>
                    <div className="flex justify-between gap-2">
                      <span>{nameOf(g.key)}</span>
                      <span className="shrink-0 text-xs text-muted">{fmtMinutes(g.minutes)}</span>
                    </div>
                    <div className="h-2 overflow-hidden rounded-full bg-track">
                      <div className={`h-full ${colorOf(g.key)}`} style={{ width: `${(100 * g.minutes) / view.groups[0].minutes}%` }} />
                    </div>
                  </div>
                ))}
              </div>

              {view.top_day && (
                <div className={`${cardClass} p-3.5`}>
                  <div className="text-[15px] font-bold">{s.topDay(strings.dayName[isoDow(atNoon(view.top_day.date))])}</div>
                  <div className="text-xs text-muted">
                    {s.topDayDetail(fmtMinutes(view.top_day.minutes), fmtMinutes(view.top_day.group.minutes), nameOf(view.top_day.group.key))}
                  </div>
                </div>
              )}
            </>
          )}
        </>
      )}
    </div>
  );
}
