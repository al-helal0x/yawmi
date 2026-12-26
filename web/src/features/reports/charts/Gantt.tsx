// Member 3 — widget 7: weekly Gantt (custom SVG). One row per day on a 24 h axis; gaps = dashed green; prayer ticks.
import { BLOCK_KIND_COLORS, BlockKindLabelAr, PrayerNameLabelAr, type BlockKind } from '@/shared/types/enums';
import type { GanttRow } from '../compute';
import Widget from '../Widget';
import { strings as s } from '../strings';
import { prayerStrings } from '../strings.prayer';
import { BRAND, GRID } from '../palette';

/** display label of a block kind; the prayer account is shown as «الصلاة وما يتصل بها» (contract §8.4) */
const kindLabel = (k: BlockKind) => (k === 'prayer' ? prayerStrings.prayerAndRelated : BlockKindLabelAr[k]);
const W = 1000, LABEL = 78, PAD_R = 10, ROW = 34, TOP = 22, X0 = LABEL, X1 = W - PAD_R;
const x = (min: number) => X0 + (min / 1440) * (X1 - X0);
const hhmm = (m: number) => `${String(Math.floor(m / 60) % 24).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;

export default function Gantt({ rows, prayerMissing, className }: { rows: GanttRow[]; prayerMissing: boolean; className?: string }) {
  const blocksCount = rows.reduce((n, r) => n + r.segments.filter((g) => g.type === 'block').length, 0);
  const H = TOP + rows.length * ROW + 6;
  const kinds = [...new Set(rows.flatMap((r) => r.segments.filter((g) => g.type === 'block').map((g) => g.kind as BlockKind)))];
  return (
    <Widget title={s.gantt} desc={s.ganttDesc} empty={blocksCount ? null : s.ganttEmpty} className={className}>
      <div className="overflow-x-auto">
        <div dir="ltr" style={{ minWidth: 560 }}>
          <svg viewBox={`0 0 ${W} ${H}`} width="100%" role="img" aria-label={s.gantt} fontFamily="Tajawal, system-ui, sans-serif">
            {[0, 3, 6, 9, 12, 15, 18, 21, 24].map((h) => (
              <g key={h}><line x1={x(h * 60)} x2={x(h * 60)} y1={TOP - 4} y2={H - 6} stroke={GRID} strokeWidth={1} /><text x={x(h * 60)} y={12} fontSize={11} textAnchor="middle" fill="#64748b">{String(h % 24).padStart(2, '0')}</text></g>
            ))}
            {rows.map((r, i) => {
              const y = TOP + i * ROW;
              return (
                <g key={r.date}>
                  <text x={LABEL - 8} y={y + ROW / 2 + 4} fontSize={12} textAnchor="end" fill="#0f172a">{s.weekdayShort(r.date)} <tspan fill="#64748b" fontSize={10}>{r.date.slice(8)}</tspan></text>
                  <rect x={X0} y={y + 2} width={X1 - X0} height={ROW - 4} rx={6} fill="#eef2f1" />
                  {r.segments.filter((g) => g.type === 'gap').map((g, k) => (
                    <rect key={`g${k}`} x={x(g.startMin)} y={y + 4} width={Math.max(2, x(g.endMin) - x(g.startMin))} height={ROW - 8} rx={5} fill="#16a34a" fillOpacity={0.07} stroke="#16a34a" strokeWidth={1.2} strokeDasharray="4 3"><title>{`${s.ganttGap} ${hhmm(g.startMin)}–${hhmm(g.endMin)}`}</title></rect>
                  ))}
                  {r.segments.filter((g) => g.type === 'block').map((g, k) => (
                    <rect key={`b${k}`} x={x(g.startMin)} y={y + 5} width={Math.max(2, x(g.endMin) - x(g.startMin))} height={ROW - 10} rx={5} fill={BLOCK_KIND_COLORS[g.kind as BlockKind]} fillOpacity={0.92}><title>{`${g.title} — ${kindLabel(g.kind as BlockKind)} ${hhmm(g.startMin)}–${hhmm(g.endMin)}`}</title></rect>
                  ))}
                  {r.prayers.map((p) => (
                    <g key={p.name}><line x1={x(p.min)} x2={x(p.min)} y1={y + 2} y2={y + ROW - 2} stroke={BRAND} strokeWidth={1.5} strokeDasharray="2 2" /><circle cx={x(p.min)} cy={y + 5} r={3} fill={BRAND}><title>{`${PrayerNameLabelAr[p.name]} ${hhmm(p.min)}`}</title></circle></g>
                  ))}
                </g>
              );
            })}
          </svg>
        </div>
      </div>
      <ul className="mt-2 flex flex-wrap gap-x-3 gap-y-1 text-xs">
        {kinds.map((k) => <li key={k} className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded" style={{ background: BLOCK_KIND_COLORS[k] }} />{kindLabel(k)}</li>)}
        <li className="flex items-center gap-1"><span className="h-2.5 w-3 rounded border border-dashed border-green-600 bg-green-50" />{s.ganttGap}</li>
        <li className="flex items-center gap-1"><span className="h-2.5 w-2.5 rounded-full bg-brand" />{PrayerNameLabelAr.fajr}…</li>
      </ul>
      {prayerMissing && <p className="mt-1 text-xs text-muted">{s.ganttPrayerMissing}</p>}
    </Widget>
  );
}
