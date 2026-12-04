// Member 3 — chart #5: actual bedtime per night (dots) over a tolerance band around the target. Shared by SleepPage and the dashboard.
import { CartesianGrid, ComposedChart, Line, ReferenceArea, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { BAD, GOOD, GRID } from '../reports/palette';
import { DEFAULT_BEDTIME_TOLERANCE_MIN } from '@/shared/constants/phase2';
import { bedtimeKey } from './sleepStats';
import type { NightResult } from './sleepAdherence';
import { adherenceStrings as a } from './strings';

const NOON = 720;
/** HH:MM → minutes since 12:00 (so 23:00 = 660 and 00:30 = 750; contiguous across midnight) */
export const keyOfHHMM = (hhmm: string) => { const [h, m] = hhmm.split(':').map(Number); return (h * 60 + m - NOON + 1440) % 1440; };
export const hhmmOfKey = (k: number) => { const v = (((k + NOON) % 1440) + 1440) % 1440; return `${String(Math.floor(v / 60)).padStart(2, '0')}:${String(v % 60).padStart(2, '0')}`; };

interface Pt { label: string; night: string; key: number; met: boolean; dev: number }

export default function AdherenceChart({ nights, targetBedtime, tolerance, height = 240 }: { nights: NightResult[]; targetBedtime: string; tolerance?: number; height?: number }) {
  const tol = tolerance ?? DEFAULT_BEDTIME_TOLERANCE_MIN;
  const target = keyOfHHMM(targetBedtime);
  const data: Pt[] = nights.map((n) => ({ label: n.night_date.slice(5), night: n.night_date, key: bedtimeKey(n.sleep_start), met: !!n.bedtime_met, dev: n.bedtime_dev_min ?? 0 }));
  const keys = [...data.map((d) => d.key), target - tol, target + tol];
  const lo = Math.floor((Math.min(...keys) - 30) / 60) * 60, hi = Math.ceil((Math.max(...keys) + 30) / 60) * 60;
  const ticks: number[] = []; for (let t = lo; t <= hi; t += 60) ticks.push(t);
  return (
    <div dir="ltr" style={{ height }} role="img" aria-label={a.title}>
      <ResponsiveContainer width="100%" height="100%">
        <ComposedChart data={data} margin={{ top: 8, right: 12, left: 0, bottom: 0 }}>
          <CartesianGrid stroke={GRID} strokeDasharray="3 3" vertical={false} />
          <XAxis dataKey="label" fontSize={11} />
          <YAxis type="number" domain={[lo, hi]} ticks={ticks} tickFormatter={hhmmOfKey} fontSize={11} width={44} />
          <ReferenceArea y1={target - tol} y2={target + tol} fill={GOOD} fillOpacity={0.12} stroke={GOOD} strokeOpacity={0.3} />
          <ReferenceLine y={target} stroke={GOOD} strokeDasharray="4 4" label={{ value: `${a.target} ${targetBedtime}`, position: 'insideTopRight', fontSize: 10, fill: GOOD }} />
          <Tooltip content={({ active, payload }) => {
            const p = active ? (payload?.[0]?.payload as Pt | undefined) : undefined;
            if (!p) return null;
            return <div dir="rtl" className="rounded-xl border border-slate-200 bg-white p-2 text-xs shadow"><div className="font-medium">{a.nightOf(p.night)}</div><div>{a.bedAt} {hhmmOfKey(p.key)} — {p.dev === 0 ? '' : `${Math.abs(p.dev)} ${a.min} ${p.dev > 0 ? a.late : a.early}`}</div><div style={{ color: p.met ? GOOD : BAD }}>{p.met ? a.metLabel : a.missedLabel}</div></div>;
          }} />
          <Line type="linear" dataKey="key" stroke="#94a3b8" strokeWidth={1.5} isAnimationActive={false}
            dot={(props: { cx?: number; cy?: number; payload?: Pt; index?: number }) => <circle key={props.index} cx={props.cx} cy={props.cy} r={6} fill={props.payload?.met ? GOOD : BAD} stroke="#fff" strokeWidth={2} />}
            activeDot={{ r: 7 }} />
        </ComposedChart>
      </ResponsiveContainer>
    </div>
  );
}
