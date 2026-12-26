// Member 3 — achievement minutes per domain (bar chart).
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { GoalDomainLabelAr, GoalDomainValues } from '@/shared/types/enums';
import type { WeeklyReport } from '../compute';
import { strings as s } from '../strings';
import { BRAND } from '../palette';

export default function DomainBars({ report }: { report: WeeklyReport }) {
  const data = GoalDomainValues.map((d) => ({ name: GoalDomainLabelAr[d], min: report.by_domain[d] ?? 0 }));
  return (
    <div dir="ltr" style={{ height: 240 }} role="img" aria-label={s.byDomain}>
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} margin={{ top: 8, right: 8, left: -12, bottom: 0 }}>
          <CartesianGrid strokeDasharray="3 3" vertical={false} />
          <XAxis dataKey="name" fontSize={12} />
          <YAxis fontSize={11} allowDecimals={false} />
          <Tooltip formatter={(v: number) => [`${v} ${s.minutes}`, s.done]} />
          <Bar dataKey="min" fill={BRAND} radius={[6, 6, 0, 0]} />
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}
