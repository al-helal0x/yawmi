// Member 3 — widget 3: stacked daily achievement columns (7 days × domains).
import { Bar, BarChart, CartesianGrid, Legend, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { GoalDomainLabelAr, GoalDomainValues } from '@/shared/types/enums';
import { fmtMinutes } from '../../ideas/ui';
import type { DomainStackRow } from '../compute';
import { DOMAIN_COLORS, GRID } from '../palette';
import Widget from '../Widget';
import { strings as s } from '../strings';

export default function DailyStack({ rows, className }: { rows: DomainStackRow[]; className?: string }) {
  const total = rows.reduce((n, r) => n + GoalDomainValues.reduce((m, d) => m + r[d], 0), 0);
  const data = rows.map((r) => ({ ...r, label: s.weekdayShort(r.date) }));
  return (
    <Widget title={s.dailyStack} value={total ? fmtMinutes(total) : undefined} desc={s.dailyStackDesc} empty={total ? null : s.dailyStackEmpty} className={className}>
      <div dir="ltr" style={{ height: 240 }} role="img" aria-label={s.dailyStack}>
        <ResponsiveContainer width="100%" height="100%">
          <BarChart data={data} margin={{ top: 8, right: 8, left: -14, bottom: 0 }}>
            <CartesianGrid stroke={GRID} strokeDasharray="3 3" vertical={false} />
            <XAxis dataKey="label" fontSize={11} /><YAxis fontSize={11} allowDecimals={false} />
            <Tooltip formatter={(v: number, n: string) => [fmtMinutes(v), n]} labelFormatter={(_, p) => (p?.[0] ? s.weekday((p[0].payload as DomainStackRow).date) : '')} />
            <Legend wrapperStyle={{ fontSize: 11 }} />
            {GoalDomainValues.map((d, i) => <Bar key={d} dataKey={d} name={GoalDomainLabelAr[d]} stackId="a" fill={DOMAIN_COLORS[d]} radius={i === GoalDomainValues.length - 1 ? [4, 4, 0, 0] : 0} />)}
          </BarChart>
        </ResponsiveContainer>
      </div>
    </Widget>
  );
}
