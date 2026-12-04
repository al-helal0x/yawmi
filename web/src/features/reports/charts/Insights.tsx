// Member 3 — widget 11: smart insights (up to 4, deterministic rules in compute.ts).
import { AlarmClock, BarChart3, Clock, Flame, Inbox, Lightbulb, Target, Car, type LucideIcon } from 'lucide-react';
import type { Insight, InsightId } from '../compute';
import Widget from '../Widget';
import { strings as s } from '../strings';

const ICON: Record<InsightId, { icon: LucideIcon; color: string }> = {
  bedtime_late: { icon: AlarmClock, color: '#dc2626' }, bedtime_streak: { icon: Flame, color: '#16a34a' }, goal_behind: { icon: Target, color: '#ea580c' },
  best_day: { icon: BarChart3, color: '#0f766e' }, free_unused: { icon: Clock, color: '#2563eb' }, inbox_backlog: { icon: Inbox, color: '#f59e0b' }, commute_up: { icon: Car, color: '#64748b' },
};

export default function Insights({ insights, className }: { insights: Insight[]; className?: string }) {
  return (
    <Widget title={s.insights} desc={s.insightsDesc} className={className}>
      {insights.length === 0 ? (
        <div className="flex items-center gap-2 rounded-xl bg-slate-50 p-4 text-sm text-muted"><Lightbulb size={18} />{s.insightsEmpty}</div>
      ) : (
        <ul className="space-y-2">
          {insights.map((i) => {
            const { icon: Icon, color } = ICON[i.id];
            return <li key={i.id} data-insight={i.id} className="flex items-start gap-3 rounded-xl bg-slate-50 p-3 text-sm"><Icon size={20} style={{ color }} className="mt-0.5 shrink-0" /><span>{i.text}</span></li>;
          })}
        </ul>
      )}
    </Widget>
  );
}
