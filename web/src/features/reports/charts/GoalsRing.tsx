// Member 3 — overall goals progress ring + per-goal bars.
import { Cell, Pie, PieChart, ResponsiveContainer } from 'recharts';
import { ProgressBar } from '../../ideas/ui';
import { goalsProgress, type WeeklyReport } from '../compute';
import { strings as s } from '../strings';
import { BRAND, TRACK } from '../palette';

export default function GoalsRing({ report }: { report: WeeklyReport }) {
  const { done, target, pct } = goalsProgress(report.goals);
  if (target === 0) return <div className="p-4 text-center text-sm text-muted">{s.goalsEmpty}</div>;
  const data = [{ name: s.done, v: Math.min(done, target) }, { name: s.remaining, v: Math.max(0, target - done) }]; // ring display only; pct itself is uncapped
  return (
    <div className="space-y-4">
      <div className="relative mx-auto" dir="ltr" style={{ height: 180, width: 180 }} role="img" aria-label={`${s.goalsRing}: ${pct}%`}>
        <ResponsiveContainer width="100%" height="100%">
          <PieChart>
            <Pie data={data} dataKey="v" innerRadius={58} outerRadius={80} startAngle={90} endAngle={-270} stroke="none">
              <Cell fill={BRAND} /><Cell fill={TRACK} />
            </Pie>
          </PieChart>
        </ResponsiveContainer>
        <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center">
          <div className="text-3xl font-bold">{pct}%</div>
          <div className="text-xs text-muted">{done}/{target} {s.minutes}</div>
        </div>
      </div>
      <ul className="space-y-2">
        {report.goals.filter((g) => g.target_min > 0).map((g) => (
          <li key={g.goal_id}>
            <div className="mb-1 flex justify-between text-sm"><span>{g.title}</span><span className="text-muted">{g.done_min}/{g.target_min}</span></div>
            <ProgressBar value={g.done_min} max={g.target_min} />
          </li>
        ))}
      </ul>
    </div>
  );
}
