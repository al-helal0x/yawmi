// Member 3 — widget 1: four KPI cards with change vs the previous week.
import { Link } from 'react-router-dom';
import { ArrowDown, ArrowUp, Minus } from 'lucide-react';
import { Card } from '@/shared/ui';
import { fmtMinutes } from '../../ideas/ui';
import type { Kpi, Kpis } from '../compute';
import { GOOD, BAD } from '../palette';
import { strings as s } from '../strings';

function Change({ k, unit, higherIsBetter = true }: { k: Kpi; unit: 'pct' | 'points'; higherIsBetter?: boolean }) {
  if (k.diff == null || k.pct == null && k.diff === 0) return <span className="text-xs text-muted">—</span>;
  const same = k.diff === 0;
  const up = k.diff > 0;
  const good = same ? null : up === higherIsBetter;
  const color = good == null ? '#64748b' : good ? GOOD : BAD;
  const Icon = same ? Minus : up ? ArrowUp : ArrowDown;
  const label = k.pct == null ? '' : unit === 'pct' ? `${Math.abs(k.pct)}%` : `${Math.abs(k.diff)} ${s.kpiPoints}`;
  return <span className="inline-flex items-center gap-1 text-xs" style={{ color }} title={s.kpiVsPrev}><Icon size={14} />{label}<span className="text-muted">{s.kpiVsPrev}</span></span>;
}

function Tile({ label, main, change, hint }: { label: string; main: string; change?: React.ReactNode; hint?: React.ReactNode }) {
  return (
    <Card className="!p-3">
      <div className="text-xs text-muted">{label}</div>
      <div className="mt-0.5 text-2xl font-bold">{main}</div>
      <div className="mt-1 min-h-4">{hint ?? change}</div>
    </Card>
  );
}

export default function KpiCards({ kpis, hasBedtimeTarget }: { kpis: Kpis; hasBedtimeTarget: boolean }) {
  const a = kpis.adherence_pct, g = kpis.goals_pct;
  return (
    <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
      <Tile label={s.kpiInvested} main={fmtMinutes(kpis.invested_min.value ?? 0)} change={<Change k={kpis.invested_min} unit="pct" />} />
      <Tile label={s.kpiAdherence} main={a.value != null ? `${a.value}%` : '—'} change={<Change k={a} unit="points" />}
        hint={!hasBedtimeTarget ? <Link to="/settings" className="text-xs text-brand">{s.kpiNoTarget}</Link> : a.value == null ? <span className="text-xs text-muted">{s.kpiNoData}</span> : undefined} />
      <Tile label={s.kpiGoals} main={g.value != null ? `${g.value}%` : '—'} change={<Change k={g} unit="points" />} hint={g.value == null ? <span className="text-xs text-muted">{s.kpiNoGoals}</span> : undefined} />
      <Tile label={s.kpiCommute} main={`${kpis.commute_hours.value ?? 0} ${s.hoursShort}`} change={<Change k={kpis.commute_hours} unit="pct" higherIsBetter={false} />} />
    </div>
  );
}
