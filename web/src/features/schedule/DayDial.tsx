// OWNER: Manager — the day dial (contracts/day_dial.md).
import { clockAngle, dialSegments, dialStart, type DialItem } from './dialGeometry';
import { formatClock } from './format';

const FILL: Record<string, [string, string]> = {
  university: ['#34557a', '#fff'], course: ['#34557a', '#fff'], work: ['#34557a', '#fff'],
  commute: ['#e4c28e', '#1f2a37'], prayer: ['#4f735f', '#fff'], sleep: ['#334155', '#fff'],
  other: ['#66625b', '#fff'], free: ['#edf1ea', '#33503f'],
};
const C = 180, R0 = 52, R1 = 156;
const point = (deg: number, r: number) => {
  const a = (deg * Math.PI) / 180;
  return [C + r * Math.sin(a), C - r * Math.cos(a)] as const;
};
const wedge = (from: number, to: number) => {
  const end = Math.min(to, from + 359.9), large = end - from > 180 ? 1 : 0;
  return `M${point(from, R1)}A${R1},${R1} 0 ${large} 1 ${point(end, R1)}L${point(end, R0)}A${R0},${R0} 0 ${large} 0 ${point(from, R0)}Z`;
};

export default function DayDial({ items, now, dayStart, centerLabel, label }: { items: DialItem[]; now: Date | null; dayStart: Date; centerLabel: string; label: string }) {
  const from = dialStart(items, now, dayStart);
  const segments = dialSegments(items, from);
  const past = now ? (now.getTime() - from.getTime()) / 120000 : 0;
  return (
    <svg viewBox="0 0 360 360" direction="rtl" role="img" aria-label={label} className="mx-auto w-full max-w-sm text-ink">
      {segments.map((s) => {
        const [fill, text] = FILL[s.kind] ?? FILL.other;
        const mid = ((s.from + s.to) / 2) % 360, size = s.to - s.from;
        const [x, y] = point(mid, 104), [tx, ty] = point(s.from, 169);
        return (
          <g key={`${s.start}-${s.title}`}>
            <path d={wedge(s.from, s.to)} fill={fill} className="stroke-surface" strokeWidth={3} strokeLinejoin="round" />
            {size >= 8 && (
              <text x={x} y={y} transform={`rotate(${mid < 180 ? mid - 90 : mid + 90} ${x} ${y})`} textAnchor="middle" dominantBaseline="middle" fontSize={size >= 20 ? 13 : 10} fontWeight={600} fill={text}>
                {s.title.length > 14 ? `${s.title.slice(0, 13)}…` : s.title}
              </text>
            )}
            {size >= 15 && <text x={tx} y={ty} textAnchor="middle" dominantBaseline="middle" fontSize={10} direction="ltr" className="fill-current">{formatClock(s.start)}</text>}
          </g>
        );
      })}
      {now && past > 0 && <path d={wedge(clockAngle(from), clockAngle(from) + past)} className="fill-surface" opacity={0.55} />}
      {now && <line x1={point(clockAngle(now), R0)[0]} y1={point(clockAngle(now), R0)[1]} x2={point(clockAngle(now), 162)[0]} y2={point(clockAngle(now), 162)[1]} stroke="#b4533c" strokeWidth={2.5} strokeLinecap="round" />}
      <circle cx={C} cy={C} r={48} className="fill-surface" />
      {now && <text x={C} y={C - 4} textAnchor="middle" fontSize={24} fontWeight={600} direction="ltr" className="fill-current">{formatClock(now)}</text>}
      <text x={C} y={now ? C + 20 : C + 5} textAnchor="middle" fontSize={13} className="fill-current">{centerLabel}</text>
    </svg>
  );
}
