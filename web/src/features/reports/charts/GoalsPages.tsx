// Member 3 (phase 4, round E) — pages per goal for the week, next to the minutes (read-only). Rendered only when a goal counts pages.
import { GoalDomainLabelAr } from '@/shared/types/enums';
import { ProgressBar } from '../../ideas/ui';
import type { WeeklyReport } from '../compute';
import Widget from '../Widget';
import { pagesStrings as s } from '../strings.pages';

export default function GoalsPages({ goals, className }: { goals: WeeklyReport['goals']; className?: string }) {
  const rows = goals.filter((g) => g.pages);
  if (rows.length === 0) return null;
  return (
    <Widget title={s.title} desc={s.desc} className={className}>
      <ul className="space-y-3" data-testid="goals-pages">
        {rows.map((g) => {
          const p = g.pages as { target: number; done: number };
          return (
            <li key={g.goal_id}>
              <div className="mb-1 flex justify-between text-sm">
                <span className="truncate">{g.title} <span className="text-xs text-muted">· {GoalDomainLabelAr[g.domain]}</span></span>
                <span className="text-xs text-muted">{p.target > 0 ? s.pagesOf(p.done, p.target) : s.pagesDone(p.done)}{g.target_min > 0 ? ` · ${g.done_min}/${g.target_min} د` : ''}</span>
              </div>
              {p.target > 0 && <ProgressBar value={p.done} max={p.target} />}
            </li>
          );
        })}
      </ul>
    </Widget>
  );
}
