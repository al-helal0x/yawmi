// Member 3 — widget 6: sleep duration area with the target line.
import { Area, AreaChart, CartesianGrid, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { NightResult } from '../../sleep/sleepAdherence';
import { fmtMinutes } from '../../ideas/ui';
import { GRID } from '../palette';
import Widget from '../Widget';
import { strings as s } from '../strings';

export default function SleepArea({ nights, targetMin, className }: { nights: NightResult[]; targetMin: number | null; className?: string }) {
  const data = nights.map((n) => ({ label: n.night_date.slice(5), h: Math.round((n.duration_min / 60) * 10) / 10, min: n.duration_min }));
  const avg = data.length ? Math.round(data.reduce((a, d) => a + d.min, 0) / data.length) : 0;
  return (
    <Widget title={s.sleepArea} value={data.length ? fmtMinutes(avg) : undefined} desc={s.sleepAreaDesc} empty={data.length ? null : s.sleepAreaEmpty} className={className}>
      <div dir="ltr" style={{ height: 220 }} role="img" aria-label={s.sleepArea}>
        <ResponsiveContainer width="100%" height="100%">
          <AreaChart data={data} margin={{ top: 8, right: 12, left: -16, bottom: 0 }}>
            <defs><linearGradient id="sleepFill" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stopColor="#334155" stopOpacity={0.5} /><stop offset="100%" stopColor="#334155" stopOpacity={0.05} /></linearGradient></defs>
            <CartesianGrid stroke={GRID} strokeDasharray="3 3" vertical={false} />
            <XAxis dataKey="label" fontSize={11} /><YAxis fontSize={11} domain={[0, 12]} />
            <Tooltip formatter={(_: number, __: string, p) => [fmtMinutes((p.payload as { min: number }).min), s.sleepArea]} />
            {targetMin != null && <ReferenceLine y={targetMin / 60} stroke="#f59e0b" strokeDasharray="4 4" label={{ value: s.targetLine, position: 'insideTopRight', fontSize: 10, fill: '#f59e0b' }} />}
            <Area type="monotone" dataKey="h" stroke="#334155" strokeWidth={2} fill="url(#sleepFill)" />
          </AreaChart>
        </ResponsiveContainer>
      </div>
    </Widget>
  );
}
