// Member 3 — widget 4: horizontal goal bars, most behind first, with an “expected by today” tick.
import { GoalDomainLabelAr } from '@/shared/types/enums';
import type { GoalBar } from '../compute';
import { BAD, DOMAIN_COLORS } from '../palette';
import Widget from '../Widget';
import { strings as s } from '../strings';
import { pagesStrings as ps } from '../strings.pages';

export default function GoalsBars({ goals, className }: { goals: GoalBar[]; className?: string }) {
  const target = goals.reduce((n, g) => n + g.target_min, 0), done = goals.reduce((n, g) => n + Math.min(g.done_min, g.target_min), 0);
  return (
    <Widget title={s.goalsBars} value={target ? `${Math.round((done / target) * 100)}%` : undefined} desc={s.goalsBarsDesc} empty={goals.length ? null : s.goalsBarsEmpty} className={className}>
      <ul className="space-y-3">
        {goals.map((g) => {
          const fill = Math.min(100, (g.done_min / g.target_min) * 100), mark = Math.min(100, (g.expected_min / g.target_min) * 100);
          const behind = g.done_min < g.expected_min;
          return (
            <li key={g.goal_id}>
              <div className="mb-1 flex justify-between text-sm"><span className="truncate">{g.title} <span className="text-xs text-muted">· {GoalDomainLabelAr[g.domain]}</span></span><span className="text-xs text-muted">{g.done_min}/{g.target_min} د · {g.pct}%{g.pages && g.pages.target > 0 ? ` · ${ps.pagesOf(g.pages.done, g.pages.target)}` : ''}</span></div>
              <div className="relative h-3 rounded-full bg-slate-100" role="progressbar" aria-valuenow={Math.round(fill)} aria-valuemin={0} aria-valuemax={100} aria-label={g.title}>
                <div className="h-full rounded-full" style={{ width: `${fill}%`, background: behind ? BAD : DOMAIN_COLORS[g.domain], opacity: behind ? 0.85 : 1 }} />
                {mark > 0 && mark < 100 && <div title={`${s.expectedToday}: ${g.expected_min} د`} className="absolute -top-1 h-5 w-0.5 bg-ink" style={{ insetInlineStart: `${mark}%` }} />}
              </div>
            </li>
          );
        })}
      </ul>
    </Widget>
  );
}
