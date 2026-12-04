// Member 3 — widget 10: average duration per route (from → to).
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { Place } from '@/shared/types/entities';
import { fmtMinutes } from '../../ideas/ui';
import type { RouteStat } from '../../places/tripStats';
import { GRID } from '../palette';
import Widget from '../Widget';
import { strings as s } from '../strings';

export default function TripsBars({ routes, places, className }: { routes: RouteStat[]; places: Place[]; className?: string }) {
  const name = (id: string | null) => places.find((p) => p.id === id)?.name ?? '؟';
  const data = routes.slice(0, 8).map((r) => ({ route: `${name(r.fromId)} ← ${name(r.toId)}`, avg: r.avgMin, count: r.count }));
  return (
    <Widget title={s.trips} value={data.length ? `${routes.reduce((n, r) => n + r.count, 0)}` : undefined} desc={s.tripsDesc} empty={data.length ? null : s.tripsEmpty} className={className}>
      <div dir="ltr" style={{ height: Math.max(140, data.length * 38 + 30) }} role="img" aria-label={s.trips}>
        <ResponsiveContainer width="100%" height="100%">
          <BarChart data={data} layout="vertical" margin={{ top: 4, right: 16, left: 8, bottom: 0 }}>
            <CartesianGrid stroke={GRID} strokeDasharray="3 3" horizontal={false} />
            <XAxis type="number" fontSize={11} allowDecimals={false} /><YAxis type="category" dataKey="route" fontSize={11} width={110} />
            <Tooltip formatter={(v: number, _n, p) => [`${fmtMinutes(v)} (${(p.payload as { count: number }).count})`, s.trips]} />
            <Bar dataKey="avg" fill="#64748b" radius={[0, 6, 6, 0]} />
          </BarChart>
        </ResponsiveContainer>
      </div>
    </Widget>
  );
}
