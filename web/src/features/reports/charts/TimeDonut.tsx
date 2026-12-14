// Member 3 — widget 2: time distribution donut (centre = total hours).
import { Cell, Pie, PieChart, ResponsiveContainer, Tooltip } from 'recharts';
import { BLOCK_KIND_COLORS, BlockKindLabelAr } from '@/shared/types/enums';
import type { LedgerKind, TimeByKind } from '../compute';
import { fmtMinutes } from '../../ideas/ui';
import Widget from '../Widget';
import { strings as s } from '../strings';
import { prayerStrings } from '../strings.prayer';

const ORDER: LedgerKind[] = ['university', 'course', 'commute', 'margin', 'prayer', 'sleep', 'work', 'free', 'crumbs', 'other'];
/** margin (commute buffer) and crumbs (< 15 min leftovers) are ledger accounts with no block kind of their own */
const COLOR: Record<LedgerKind, string> = { ...BLOCK_KIND_COLORS, margin: '#a8b4c4', crumbs: '#d4d4d8' };
const LABEL: Record<LedgerKind, string> = { ...BlockKindLabelAr, margin: s.ledgerMargin, crumbs: s.ledgerCrumbs, prayer: prayerStrings.prayerAndRelated };

export default function TimeDonut({ byKind, className }: { byKind: TimeByKind; className?: string }) {
  const data = ORDER.map((k) => ({ kind: k, name: LABEL[k], value: byKind[k] ?? 0 })).filter((d) => d.value > 0);
  const total = data.reduce((n, d) => n + d.value, 0);
  return (
    <Widget title={s.timeByKind} value={total ? `${Math.round(total / 60)} ${s.hoursShort}` : undefined} desc={s.timeByKindDesc} empty={total ? null : s.timeByKindEmpty} className={className}>
      <div className="relative mx-auto" dir="ltr" style={{ height: 200, width: '100%', maxWidth: 240 }} role="img" aria-label={s.timeByKind}>
        <ResponsiveContainer width="100%" height="100%">
          <PieChart>
            <Pie data={data} dataKey="value" nameKey="name" innerRadius={62} outerRadius={90} paddingAngle={1} stroke="none">
              {data.map((d) => <Cell key={d.kind} fill={COLOR[d.kind]} />)}
            </Pie>
            <Tooltip formatter={(v: number, n: string) => [fmtMinutes(v), n]} />
          </PieChart>
        </ResponsiveContainer>
        <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center"><div className="text-2xl font-bold">{Math.round(total / 60)}</div><div className="text-xs text-muted">{s.hoursShort} {s.timeTotal}</div></div>
      </div>
      <ul className="mt-2 grid grid-cols-2 gap-x-3 gap-y-1 text-xs">
        {data.map((d) => <li key={d.kind} className="flex items-center gap-1.5"><span className="h-2.5 w-2.5 rounded-full" style={{ background: COLOR[d.kind] }} />{d.name}<span className="ms-auto text-muted">{fmtMinutes(d.value)}</span></li>)}
      </ul>
    </Widget>
  );
}
