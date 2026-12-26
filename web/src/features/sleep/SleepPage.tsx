// Member 3 — recent sleep, manual entry, duration chart and regularity.
import { useMemo, useState } from 'react';
import { Bar, BarChart, CartesianGrid, ReferenceLine, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { SleepLog } from '@/shared/types/entities';
import { Button, EmptyState, Spinner } from '@/shared/ui';
import { ErrorNote, cardClass, fmtDate, fmtMinutes, fmtTime } from '../ideas/ui';
import { Link } from 'react-router-dom';
import SleepForm from './SleepForm';
import { ACCENT, BRAND, GRID } from '../reports/palette';
import { PrayerNameLabelAr } from '@/shared/types/enums';
import AdherenceChart from './AdherenceChart';
import { sleepAdherence } from './sleepAdherence';
import { useSleepPrayerMap, useSleepTargets } from './hooksSettings';
import { hasBedtimeTarget } from './sleepAdherence';
import { adherenceStrings as ad } from './strings';
import { useSleepLogs } from './hooks';
import { nightly, sleepMinutes, summarize } from './sleepStats';
import { strings as s } from './strings';

export default function SleepPage() {
  const { data: logs = [], isLoading, error } = useSleepLogs();
  const [editing, setEditing] = useState<SleepLog | 'new' | null>(null);
  const live = useMemo(() => logs.filter((l) => !l.deleted_at).sort((a, b) => b.sleep_end.localeCompare(a.sleep_end)), [logs]);
  const sum = useMemo(() => summarize(live.slice(0, 14)), [live]);
  const data = useMemo(() => nightly(live, 14), [live]);
  const targets = useSleepTargets();
  const prayerMap = useSleepPrayerMap(targets, live);
  const prayerKey = JSON.stringify(prayerMap);
  // eslint-disable-next-line react-hooks/exhaustive-deps
  const adh = useMemo(() => sleepAdherence(targets, live, prayerMap), [targets, live, prayerKey]);
  const hasTarget = hasBedtimeTarget(targets);
  const targetText = targets.bedtime_prayer ? `${PrayerNameLabelAr[targets.bedtime_prayer]} ${(targets.bedtime_offset_min ?? 0) >= 0 ? '+' : '−'} ${Math.abs(targets.bedtime_offset_min ?? 0)}` : targets.target_bedtime;
  const last14 = adh.nights.slice(-14);

  const adherenceCard = (
    <div data-testid="adherence-card">
    <div className={`${cardClass} space-y-3 px-4 py-3.5`}>
      <div className="flex items-baseline justify-between"><h2 className="text-[15px] font-bold">{ad.title}</h2>{hasTarget && <span className="text-xs text-muted">{ad.target}: <span dir="ltr">{targetText}</span></span>}</div>
      {!hasTarget ? (
        <div className="rounded-xl bg-fill p-3 text-sm text-ink">{ad.setTargetHint} — <Link to="/settings" className="font-medium text-brand underline">{ad.setTarget}</Link></div>
      ) : adh.tracked_nights === 0 ? <div className="p-4 text-center text-sm text-muted">{ad.noNights}</div> : (
        <>
          <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
            <div><div className="text-xs text-muted">{ad.rate}</div><div className="text-2xl font-bold">{adh.bedtime_rate_pct ?? 0}%</div></div>
            <div><div className="text-xs text-muted">{ad.streak}</div><div className="text-2xl font-bold">{adh.bedtime_streak ?? 0}</div><div className="text-xs text-muted">{ad.streakUnit(adh.bedtime_streak ?? 0)}</div></div>
            <div><div className="text-xs text-muted">{ad.met}</div><div className="text-2xl font-bold text-green-600">{adh.bedtime_met_nights ?? 0}</div></div>
            <div><div className="text-xs text-muted">{ad.missed}</div><div className="text-2xl font-bold text-red-600">{adh.tracked_nights - (adh.bedtime_met_nights ?? 0)}</div></div>
          </div>
          {adh.avg_bedtime_dev_min != null && <div className="text-xs text-muted">{ad.avgDev}: {Math.abs(adh.avg_bedtime_dev_min)} {ad.min} {adh.avg_bedtime_dev_min >= 0 ? ad.late : ad.early}{adh.wake_met_nights != null ? ` · ${ad.wakeMet}: ${adh.wake_met_nights}/${adh.tracked_nights}` : ''}</div>}
          <p className="text-xs text-muted">{ad.chartDesc}</p>
          <AdherenceChart nights={last14} targetBedtime={targets.target_bedtime} anchorLabel={targets.bedtime_prayer ? (targetText ?? undefined) : undefined} tolerance={targets.bedtime_tolerance_min} />
        </>
      )}
    </div>
    </div>
  );

  return (
    <div className="mx-auto max-w-3xl space-y-3">
      <Button className="min-h-11 w-full" onClick={() => setEditing('new')}>{s.add}</Button>
      <ErrorNote error={error} />
      {isLoading ? <Spinner /> : live.length === 0 ? <><div className={cardClass}><EmptyState title={s.empty} hint={s.emptyHint} /></div>{adherenceCard}</> : (
        <>
          <div className="grid grid-cols-2 gap-2">
            <div className={`${cardClass} px-4 py-3.5`}><div className="text-[13px] text-muted">{s.avg}</div><div className="text-2xl font-bold">{fmtMinutes(sum.avgMin)}</div></div>
            <div className={`${cardClass} px-4 py-3.5`}>
              <div className="text-[13px] text-muted">{s.regularity}</div>
              <div className="text-2xl font-bold">{sum.regularity ? s.regLabels[sum.regularity] : '—'}</div>
              <div className="text-xs text-muted">{sum.bedtimeStdMin != null ? `${s.regularityHint}: ±${sum.bedtimeStdMin} د` : s.notEnough}</div>
            </div>
          </div>
          {adherenceCard}
          <div className={`${cardClass} px-4 py-3.5`}>
            <div className="mb-2 text-[15px] font-bold">{s.chartTitle}</div>
            <div dir="ltr" style={{ height: 220 }}>
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={data} margin={{ top: 8, right: 8, left: -16, bottom: 0 }}>
                  <CartesianGrid stroke={GRID} strokeDasharray="3 3" vertical={false} />
                  <XAxis dataKey="date" tickFormatter={(d: string) => d.slice(5)} fontSize={11} />
                  <YAxis fontSize={11} domain={[0, 12]} />
                  <Tooltip formatter={(v: number) => [`${v} ${s.hours}`, s.title]} />
                  <ReferenceLine y={8} stroke={ACCENT} strokeDasharray="4 4" />
                  <Bar dataKey="hours" fill={BRAND} radius={[6, 6, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            </div>
          </div>
          <section className="space-y-2">
            <h3 className="px-1 text-[15px] font-bold">{s.recent}</h3>
            <ul className="space-y-2">
              {live.slice(0, 20).map((l) => (
                <li key={l.id}>
                  <button type="button" onClick={() => setEditing(l)} className="w-full text-start">
                    <div className={`${cardClass} flex min-h-20 items-center justify-between gap-2 px-3.5 py-2 hover:bg-brand-light`}>
                      <div>
                        <div className="text-[15px] font-bold">{fmtDate(l.sleep_end)}</div>
                        <div className="text-[13px] text-muted">{s.bedAt} {fmtTime(l.sleep_start)} · {s.wakeAt} {fmtTime(l.sleep_end)} · {l.source === 'watch' ? s.sourceWatch : s.sourceManual}{l.quality ? ` · ${l.quality}/5` : ''}</div>
                      </div>
                      <span className="shrink-0 rounded-full bg-fill px-2 py-0.5 text-[13px]">{fmtMinutes(sleepMinutes(l))}</span>
                    </div>
                  </button>
                </li>
              ))}
            </ul>
          </section>
        </>
      )}
      {editing && <SleepForm log={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
    </div>
  );
}
