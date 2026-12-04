// OWNER: Member 2 — day timeline: blocks, free gaps with suggestions, prayer strip, quick actions.
import { useMemo, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { ChevronLeft, ChevronRight, Moon, Pencil, Plus, SkipForward } from 'lucide-react';
import { Button, Card, EmptyState, PageHeader, Spinner } from '@/shared/ui';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
import type { CalEvent } from '@/shared/types/entities';
import type { Gap, ResolvedBlock, Suggestion } from '@/shared/types/engine';
import { BLOCK_KIND_COLORS, BlockKindLabelAr, EventStatusLabelAr } from '@/shared/types/enums';
import { toISODate } from '@/shared/lib/time';
import PrayerStrip from '@/features/prayer/PrayerStrip';
import { suggestForGap } from '@/features/goals/suggest';
import EventForm from './EventForm';
import { addDaysISO, isValidISODate, weekStartISOFor } from './dates';
import { buildTimeline, dayTotals, gapRemaining } from './engine/buildDay';
import { draftFromBlock, eventDraftToPayload } from './eventDraft';
import { anchorBadge, formatClock, formatDayLabel, formatDuration } from './format';
import { useDay, useLogActivity, useNow } from './hooks';
import { strings } from './strings';

const S = strings.today;

/** suggestForGap belongs to Member 3; a failure there must never break the day view. */
function safeSuggest(input: Parameters<typeof suggestForGap>[0]): Suggestion[] {
  try { return suggestForGap(input) ?? []; } catch { return []; }
}

function DayBar({ blocks, gaps, start, end, now, showNow }: { blocks: ResolvedBlock[]; gaps: Gap[]; start: Date; end: Date; now: Date; showNow: boolean }) {
  const span = end.getTime() - start.getTime();
  if (!(span > 0)) return null;
  const pct = (ms: number) => Math.min(100, Math.max(0, ((ms - start.getTime()) / span) * 100));
  const seg = (s: string, e: string) => ({ insetInlineStart: `${pct(new Date(s).getTime())}%`, width: `${Math.max(0.4, pct(new Date(e).getTime()) - pct(new Date(s).getTime()))}%` });
  return (
    <div className="relative h-3 overflow-hidden rounded-full bg-slate-100" role="img" aria-label={S.dayBar}>
      {gaps.map((g) => <div key={g.start} className="absolute inset-y-0 bg-kind-free/30" style={seg(g.start, g.end)} />)}
      {blocks.map((b, i) => <div key={`${b.start}-${i}`} className="absolute inset-y-0" style={{ ...seg(b.start, b.end), background: BLOCK_KIND_COLORS[b.kind] }} />)}
      {showNow && now >= start && now <= end && <div className="absolute inset-y-0 w-0.5 bg-accent" style={{ insetInlineStart: `${pct(now.getTime())}%` }} title={S.now} />}
    </div>
  );
}

export default function TodayPage() {
  const [params, setParams] = useSearchParams();
  const todayISO = toISODate(new Date());
  const q = params.get('date');
  const dateISO = isValidISODate(q) ? q : todayISO;
  const isToday = dateISO === todayISO;
  const go = (iso: string) => setParams(iso === todayISO ? {} : { date: iso }, { replace: true });

  const now = useNow();
  const day = useDay(dateISO);
  const goalsQ = useRows('goals');
  const actsQ = useRows('activities');
  const placesQ = useRows('places');
  const eventsQ = useRows('events');
  const routinesQ = useRows('routines');
  const upsertEvent = useUpsertRow('events');
  const logger = useLogActivity();

  const [formState, setFormState] = useState<null | { event?: CalEvent; block?: ResolvedBlock }>(null);
  const [started, setStarted] = useState<Set<string>>(new Set());
  const [failedKey, setFailedKey] = useState<string | null>(null);

  const goals = useMemo(() => (goalsQ.data ?? []).filter((g) => g.active), [goalsQ.data]);
  const goalById = useMemo(() => new Map((goalsQ.data ?? []).map((g) => [g.id, g])), [goalsQ.data]);
  const placeById = useMemo(() => new Map((placesQ.data ?? []).map((p) => [p.id, p])), [placesQ.data]);
  const routineById = useMemo(() => new Map((routinesQ.data ?? []).map((r) => [r.id, r])), [routinesQ.data]);
  const eventById = useMemo(() => new Map((eventsQ.data ?? []).map((e) => [e.id, e])), [eventsQ.data]);

  const weekStartISO = weekStartISOFor(dateISO, day.settings.week_start_day);
  const weekDone = useMemo(
    () => (actsQ.data ?? []).filter((a) => a.status === 'done' && toISODate(new Date(a.started_at)) >= weekStartISO && toISODate(new Date(a.started_at)) < addDaysISO(weekStartISO, 7)),
    [actsQ.data, weekStartISO],
  );

  const bedtime = /^([01]?\d|2[0-3]):[0-5]\d$/.test(day.settings.target_bedtime ?? '') ? (day.settings.target_bedtime as string).padStart(5, '0') : null;
  const timeline = useMemo(() => buildTimeline(day.blocks, day.gaps), [day.blocks, day.gaps]);
  const totals = useMemo(() => dayTotals(day.blocks, day.gaps), [day.blocks, day.gaps]);

  const start = async (key: string, s: Suggestion) => {
    setFailedKey(null);
    try {
      await logger.log({ goalId: s.goalId, title: s.title, domain: s.domain, minutes: s.minutes });
      setStarted((p) => new Set(p).add(key));
    } catch { setFailedKey(key); }
  };

  const skipRoutine = (b: ResolvedBlock) => upsertEvent.mutate(eventDraftToPayload(draftFromBlock(b, 'skipped')));

  if (day.isLoading) return <Spinner />;

  const StartButton = ({ k, s }: { k: string; s: Suggestion }) => (
    <Button className="shrink-0 !px-3 !py-1" disabled={started.has(k) || logger.isPending} onClick={() => void start(k, s)}>
      {started.has(k) ? strings.gap.started : strings.gap.start}
    </Button>
  );

  return (
    <div className="space-y-4">
      <PageHeader
        title={S.title}
        actions={<Button onClick={() => setFormState({})}><Plus size={16} className="me-1 inline" />{S.addEvent}</Button>}
      />

      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-1">
          <button aria-label={S.prevDay} onClick={() => go(addDaysISO(dateISO, -1))} className="rounded-lg p-2 hover:bg-slate-100"><ChevronRight size={20} /></button>
          <button aria-label={S.nextDay} onClick={() => go(addDaysISO(dateISO, 1))} className="rounded-lg p-2 hover:bg-slate-100"><ChevronLeft size={20} /></button>
          {!isToday && <Button variant="ghost" className="!py-1" onClick={() => go(todayISO)}>{S.todayBtn}</Button>}
        </div>
        <div className="font-medium">{formatDayLabel(dateISO)}</div>
      </div>

      <PrayerStrip dateISO={dateISO} />

      {day.prayerUnavailable && <p role="status" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">{S.prayerUnavailable}</p>}

      <div className="grid grid-cols-3 gap-2 text-center">
        <Card><div className="text-base font-bold text-kind-free tabular-nums sm:text-xl">{formatDuration(totals.usableMin)}</div><div className="text-xs text-muted">{S.free}</div></Card>
        <Card><div className="text-base font-bold tabular-nums sm:text-xl">{formatDuration(totals.commuteMin)}</div><div className="text-xs text-muted">{S.commute}</div></Card>
        <Card><div className="text-base font-bold tabular-nums sm:text-xl">{totals.blocksCount}</div><div className="text-xs text-muted">{S.blocks}</div></Card>
      </div>

      <DayBar blocks={day.blocks} gaps={day.gaps} start={day.dayStart} end={day.dayEnd} now={now} showNow={isToday} />

      {timeline.length === 0 ? (
        <Card>
          <EmptyState title={S.emptyTitle} hint={S.emptyHint} />
          <div className="pb-2 text-center"><Link to="/routines" className="text-sm font-medium text-brand hover:underline">{S.emptyCta}</Link></div>
        </Card>
      ) : (
        <ol className="space-y-2">
          {timeline.map((item) => {
            if (item.type === 'gap') {
              const g = item.gap;
              const rem = isToday ? gapRemaining(g, now, day.settings.safety_margin_pct) : { minutes: g.minutes, usableMinutes: g.usableMinutes, inProgress: false };
              const past = isToday && rem === null;
              const suggestions = rem && isToday
                ? safeSuggest({ gapMin: rem.usableMinutes, goals, activities: weekDone, weekStartISO })
                : [];
              return (
                <li key={`g-${g.start}`} className={`rounded-xl border border-dashed p-3 ${past ? 'border-slate-200 bg-slate-50 text-muted' : 'border-kind-free/60 bg-green-50/60'}`}>
                  <div className="flex flex-wrap items-baseline justify-between gap-2">
                    <div className="font-medium">{strings.gap.title(formatDuration(g.minutes))}</div>
                    <div className="text-xs text-muted tabular-nums" dir="ltr">{formatClock(g.start)} – {formatClock(g.end)}</div>
                  </div>
                  <div className="text-xs text-muted">
                    {past ? strings.gap.past : rem?.inProgress ? strings.gap.remaining(formatDuration(rem.minutes)) : strings.gap.usable(formatDuration(g.usableMinutes))}
                  </div>
                  {isToday && rem && (
                    suggestions.length > 0 ? (
                      <ul className="mt-2 space-y-1.5">
                        {suggestions.map((s, i) => {
                          const k = `${g.start}|${s.goalId ?? s.title}|${i}`;
                          return (
                            <li key={k} className="flex items-center gap-2 rounded-lg bg-white p-2 shadow-sm">
                              <div className="min-w-0 flex-1">
                                <div className="truncate text-sm font-medium">{s.title} · {formatDuration(s.minutes)}</div>
                                <div className="truncate text-xs text-muted">{s.reason}</div>
                                {failedKey === k && <div role="alert" className="text-xs text-red-600">{strings.gap.startFailed}</div>}
                              </div>
                              <StartButton k={k} s={s} />
                            </li>
                          );
                        })}
                      </ul>
                    ) : (
                      <div className="mt-1 text-xs text-muted">
                        {goals.length === 0 ? <>{strings.gap.noGoals} <Link to="/goals" className="text-brand hover:underline">{strings.gap.goalsLink}</Link></> : strings.gap.noSuggestions}
                      </div>
                    )
                  )}
                </li>
              );
            }

            const b = item.block;
            const routine = b.routineId ? routineById.get(b.routineId) : undefined;
            const event = b.eventId ? eventById.get(b.eventId) : undefined;
            const color = (!event && routine?.color) || BLOCK_KIND_COLORS[b.kind];
            const mins = Math.round((new Date(b.end).getTime() - new Date(b.start).getTime()) / 60000);
            const place = b.placeId ? placeById.get(b.placeId) : undefined;
            const companion = b.kind === 'commute' && b.companionGoalId ? goalById.get(b.companionGoalId) : undefined;
            const bk = `b-${b.routineId ?? ''}-${b.eventId ?? ''}-${b.start}`;
            const active = isToday && now >= new Date(b.start) && now < new Date(b.end);
            return (
              <li key={bk} className={`rounded-xl border bg-surface p-3 shadow-sm ${active ? 'border-accent' : 'border-slate-100'} ${event?.status === 'skipped' ? 'opacity-60' : ''}`}>
                <div className="flex gap-3">
                  <span className="w-1.5 shrink-0 rounded-full" style={{ background: color }} aria-hidden />
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className={`font-medium ${event?.status === 'done' ? 'line-through' : ''}`}>{b.title}</span>
                      <span className="rounded-full px-2 py-0.5 text-xs text-white" style={{ background: color }}>{BlockKindLabelAr[b.kind]}</span>
                      {event && <span className="rounded-full bg-canvas px-2 py-0.5 text-xs text-muted">{event.is_exception ? strings.block.exception : strings.block.event} · {EventStatusLabelAr[event.status]}</span>}
                      {event?.anchor_prayer && <span className="rounded-full bg-brand-light px-2 py-0.5 text-xs text-brand-dark" title={strings.eventForm.anchor}>{anchorBadge(event.anchor_prayer, event.anchor_offset_min)}</span>}
                    </div>
                    <div className="mt-0.5 text-xs text-muted">
                      <span className="tabular-nums" dir="ltr">{formatClock(b.start)} – {formatClock(b.end)}</span> · {formatDuration(mins)}{place ? ` · ${place.name}` : ''}
                    </div>
                    {companion && (
                      <div className="mt-2 flex items-center gap-2 rounded-lg bg-slate-50 p-2">
                        <div className="min-w-0 flex-1">
                          <div className="text-xs font-medium text-brand">{strings.commute.investable}</div>
                          <div className="truncate text-sm">{strings.commute.investIn(companion.title)}</div>
                          {failedKey === bk && <div role="alert" className="text-xs text-red-600">{strings.gap.startFailed}</div>}
                        </div>
                        {isToday && <StartButton k={bk} s={{ goalId: companion.id, title: companion.title, domain: companion.domain, minutes: mins, reason: strings.commute.investable }} />}
                      </div>
                    )}
                  </div>
                  <div className="flex shrink-0 flex-col items-end gap-1">
                    {event ? (
                      <button aria-label={strings.block.editEvent} title={strings.block.editEvent} onClick={() => setFormState({ event })} className="rounded-lg p-1.5 text-muted hover:bg-slate-100"><Pencil size={16} /></button>
                    ) : b.routineId ? (
                      <>
                        <button aria-label={strings.block.editToday} title={strings.block.editToday} onClick={() => setFormState({ block: b })} className="rounded-lg p-1.5 text-muted hover:bg-slate-100"><Pencil size={16} /></button>
                        <button aria-label={strings.block.skipToday} title={strings.block.skipToday} onClick={() => skipRoutine(b)} className="rounded-lg p-1.5 text-muted hover:bg-slate-100"><SkipForward size={16} /></button>
                      </>
                    ) : null}
                  </div>
                </div>
              </li>
            );
          })}
        </ol>
      )}

      {bedtime && (
        <div className="flex items-center gap-2 rounded-xl bg-indigo-50 px-3 py-2 text-sm text-indigo-900" role="note">
          <Moon size={16} aria-hidden />
          <span className="font-medium">{S.bedtime}</span>
          <span className="tabular-nums" dir="ltr">{bedtime}</span>
        </div>
      )}

      <div className="text-center"><Link to="/routines" className="text-sm text-brand hover:underline">{S.manageRoutines}</Link></div>

      {formState && <EventForm dateISO={dateISO} event={formState.event} fromBlock={formState.block} onClose={() => setFormState(null)} />}
    </div>
  );
}
