// Member 3 — this week vs previous week.
import { ArrowDown, ArrowUp, Minus } from 'lucide-react';
import { fmtMinutes } from '../../ideas/ui';
import { delta, type WeeklyReport } from '../compute';
import { strings as s } from '../strings';

type Row = { label: string; cur: number; prev: number; fmt: (n: number) => string; higherIsBetter: boolean };

export default function Comparison({ current, previous }: { current: WeeklyReport; previous: WeeklyReport }) {
  const num = (n: number) => String(n);
  const rows: Row[] = [
    { label: s.invested, cur: current.invested_min, prev: previous.invested_min, fmt: fmtMinutes, higherIsBetter: true },
    { label: s.activities, cur: current.activities_count, prev: previous.activities_count, fmt: num, higherIsBetter: true },
    { label: s.ideas, cur: current.ideas_captured, prev: previous.ideas_captured, fmt: num, higherIsBetter: true },
    { label: s.sleepAvg, cur: current.avg_sleep_min, prev: previous.avg_sleep_min, fmt: fmtMinutes, higherIsBetter: true },
    { label: s.commute, cur: current.commute_min, prev: previous.commute_min, fmt: fmtMinutes, higherIsBetter: false },
  ];
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-sm">
        <thead><tr className="text-muted"><th className="py-1 text-start font-normal" /><th className="px-2 text-start font-normal">{s.thisWeekCol}</th><th className="px-2 text-start font-normal">{s.prevWeekCol}</th><th className="px-2 text-start font-normal">{s.vsPrev}</th></tr></thead>
        <tbody>
          {rows.map((r) => {
            const d = delta(r.cur, r.prev);
            const good = d.diff === 0 ? null : (d.diff > 0) === r.higherIsBetter;
            const color = good == null ? 'text-muted' : good ? 'text-green-600' : 'text-red-600';
            return (
              <tr key={r.label} className="border-t border-slate-100">
                <td className="py-2">{r.label}</td><td className="px-2 font-medium">{r.fmt(r.cur)}</td><td className="px-2 text-muted">{r.fmt(r.prev)}</td>
                <td className={`px-2 ${color}`}><span className="inline-flex items-center gap-1" dir="ltr">
                  {d.diff === 0 ? <Minus size={14} /> : d.diff > 0 ? <ArrowUp size={14} /> : <ArrowDown size={14} />}{d.pct != null ? `${Math.abs(d.pct)}%` : d.diff === 0 ? '0' : r.fmt(Math.abs(d.diff))}
                </span></td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}
