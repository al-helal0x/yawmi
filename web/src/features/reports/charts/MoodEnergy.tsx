// Member 3 — mood & energy (1–5) from the journal.
import { CartesianGrid, Legend, Line, LineChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { WeeklyReport } from '../compute';
import { strings as s } from '../strings';

export default function MoodEnergy({ report }: { report: WeeklyReport }) {
  const data = report.daily.map((d) => ({ date: d.date.slice(5), mood: d.mood, energy: d.energy }));
  if (!data.some((d) => d.mood != null || d.energy != null)) return <div className="p-4 text-center text-sm text-muted">{s.noData}</div>;
  return (
    <div dir="ltr" style={{ height: 220 }} role="img" aria-label={s.moodEnergy}>
      <ResponsiveContainer width="100%" height="100%">
        <LineChart data={data} margin={{ top: 8, right: 8, left: -24, bottom: 0 }}>
          <CartesianGrid strokeDasharray="3 3" vertical={false} />
          <XAxis dataKey="date" fontSize={11} /><YAxis fontSize={11} domain={[1, 5]} ticks={[1, 2, 3, 4, 5]} />
          <Tooltip /><Legend />
          <Line name={s.mood} type="monotone" dataKey="mood" stroke="#f59e0b" strokeWidth={2} dot={{ r: 3 }} connectNulls />
          <Line name={s.energy} type="monotone" dataKey="energy" stroke="#2563eb" strokeWidth={2} dot={{ r: 3 }} connectNulls />
        </LineChart>
      </ResponsiveContainer>
    </div>
  );
}
