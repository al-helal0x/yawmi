// Member 3 — daily sleep line.
import { CartesianGrid, Line, LineChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { WeeklyReport } from '../compute';
import { strings as s } from '../strings';

export default function SleepLine({ report }: { report: WeeklyReport }) {
  const data = report.daily.map((d) => ({ date: d.date.slice(5), h: d.sleep_min > 0 ? Math.round((d.sleep_min / 60) * 10) / 10 : null }));
  return (
    <div dir="ltr" style={{ height: 220 }} role="img" aria-label={s.sleepLine}>
      <ResponsiveContainer width="100%" height="100%">
        <LineChart data={data} margin={{ top: 8, right: 8, left: -16, bottom: 0 }}>
          <CartesianGrid strokeDasharray="3 3" vertical={false} />
          <XAxis dataKey="date" fontSize={11} /><YAxis fontSize={11} domain={[0, 12]} />
          <Tooltip formatter={(v: number) => [`${v} ${s.hours}`, '']} />
          <Line type="monotone" dataKey="h" stroke="#334155" strokeWidth={2} dot={{ r: 3 }} connectNulls />
        </LineChart>
      </ResponsiveContainer>
    </div>
  );
}
