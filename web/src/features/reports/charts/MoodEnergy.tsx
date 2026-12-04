// Member 3 — widget 8: mood & energy (1–5) from the journal.
import { CartesianGrid, Legend, Line, LineChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { WeeklyReport } from '../compute';
import { GRID } from '../palette';
import Widget from '../Widget';
import { strings as s } from '../strings';

export default function MoodEnergy({ report, className }: { report: WeeklyReport; className?: string }) {
  const data = report.daily.map((d) => ({ date: s.weekdayShort(d.date), mood: d.mood, energy: d.energy }));
  const any = data.some((d) => d.mood != null || d.energy != null);
  return (
    <Widget title={s.moodEnergy} desc={s.moodEnergyDesc} empty={any ? null : s.moodEnergyEmpty} className={className}>
      <div dir="ltr" style={{ height: 220 }} role="img" aria-label={s.moodEnergy}>
        <ResponsiveContainer width="100%" height="100%">
          <LineChart data={data} margin={{ top: 8, right: 8, left: -24, bottom: 0 }}>
            <CartesianGrid stroke={GRID} strokeDasharray="3 3" vertical={false} />
            <XAxis dataKey="date" fontSize={11} /><YAxis fontSize={11} domain={[1, 5]} ticks={[1, 2, 3, 4, 5]} />
            <Tooltip /><Legend wrapperStyle={{ fontSize: 11 }} />
            <Line name={s.mood} type="linear" dataKey="mood" stroke="#f59e0b" strokeWidth={2} dot={{ r: 3 }} connectNulls />
            <Line name={s.energy} type="linear" dataKey="energy" stroke="#2563eb" strokeWidth={2} dot={{ r: 3 }} connectNulls />
          </LineChart>
        </ResponsiveContainer>
      </div>
    </Widget>
  );
}
