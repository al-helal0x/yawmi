// Member 3 — widget 9: ideas funnel donut by status.
import { Cell, Pie, PieChart, ResponsiveContainer, Tooltip } from 'recharts';
import { IdeaStatusLabelAr, IdeaStatusValues, type IdeaStatus } from '@/shared/types/enums';
import { IDEA_STATUS_COLORS } from '../palette';
import Widget from '../Widget';
import { strings as s } from '../strings';

export default function IdeasDonut({ counts, className }: { counts: Record<IdeaStatus, number>; className?: string }) {
  const data = IdeaStatusValues.map((k) => ({ k, name: IdeaStatusLabelAr[k], value: counts[k] })).filter((d) => d.value > 0);
  const total = IdeaStatusValues.reduce((n, k) => n + counts[k], 0);
  return (
    <Widget title={s.ideasFunnel} value={total || undefined} desc={s.ideasFunnelDesc} empty={total ? null : s.ideasFunnelEmpty} className={className}>
      <div className="relative mx-auto" dir="ltr" style={{ height: 170, width: 170 }} role="img" aria-label={s.ideasFunnel}>
        <ResponsiveContainer width="100%" height="100%">
          <PieChart><Pie data={data} dataKey="value" nameKey="name" innerRadius={50} outerRadius={75} paddingAngle={2} stroke="none">{data.map((d) => <Cell key={d.k} fill={IDEA_STATUS_COLORS[d.k]} />)}</Pie><Tooltip /></PieChart>
        </ResponsiveContainer>
        <div className="pointer-events-none absolute inset-0 flex items-center justify-center text-2xl font-bold">{total}</div>
      </div>
      <ul className="mt-2 grid grid-cols-2 gap-1 text-xs">
        {IdeaStatusValues.map((k) => <li key={k} className="flex items-center gap-1.5"><span className="h-2.5 w-2.5 rounded-full" style={{ background: IDEA_STATUS_COLORS[k] }} />{IdeaStatusLabelAr[k]}<span className="ms-auto text-muted">{counts[k]}</span></li>)}
      </ul>
    </Widget>
  );
}
