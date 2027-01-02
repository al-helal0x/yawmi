// OWNER: Member 2 — day timeline: blocks, free gaps with suggestions, prayer strip, quick actions.
import { useEffect, useMemo, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { CalendarClock, CheckCheck, ChevronLeft, ChevronRight, Moon, Pencil, Plus, SkipForward, Timer } from 'lucide-react';
import { Button, Card, EmptyState, Spinner } from '@/shared/ui';
import { useRows } from '@/shared/lib/useTable';
import type { CalEvent } from '@/shared/types/entities';
import type { Gap, ResolvedBlock, Suggestion } from '@/shared/types/engine';
import { BLOCK_KIND_COLORS, BlockKindLabelAr, EventStatusLabelAr } from '@/shared/types/enums';
import { toISODate } from '@/shared/lib/time';
import PrayerStrip from '@/features/prayer/PrayerStrip';
import { suggestForGap } from '@/features/goals/suggest';
import EventForm from './EventForm';
import NowAndNextCard from './NowAndNextCard';
import NowActions from './NowActions';
import LateShiftPanel from './LateShiftPanel';
import DayRoutine from './DayRoutine';
import QuranTodayCard from './QuranTodayCard';
import NeedsYou from './NeedsYou';
import DayDial from './DayDial';
import { consumeNewParam } from './todayView';
import StartPicker from './timer/StartPicker';
import TimerCard from './timer/TimerCard';
import { useTimer, type StopResult } from './timer/useTimer';
import { TIMER } from './strings.timer';
import FieldQuestionPanel from './field/FieldQuestionPanel';
import { MomentTasks, UpcomingTasks } from './field/MomentTasks';
import DayTasksPanel from './DayTasksPanel';
import HabitsTodaySection from '@/features/habits/HabitsTodaySection';
import StepsTodayCard from '@/features/habits/StepsTodayCard';
import WhatNow from './WhatNow';
import { tk } from './strings.tasks';
import { addDaysISO, isValidISODate, weekStartISOFor } from './dates';
import { buildTimeline, dayTotals, gapRemaining, type TimelineItem } from './engine/buildDay';
import OccurrenceModal from './OccurrenceModal';
import { availableActions, defaultTimes, type OccurrenceAction } from './occurrenceUi';
import { useOccurrence } from './useOccurrence';
import type { EngineBlock } from './engine/phase3';
import { anchorBadge, formatClock, formatDayLabel, formatDuration } from './format';
import { useDay, useLogActivity, useNow } from './hooks';
import { strings } from './strings';
import { occ } from './strings.occurrence';

import { dayProgress } from '@/features/today';
import { strings as SHELL } from '@/app/layout/strings';
import { daySteps } from './daySteps';
import { DAY_STEPS } from './strings.daySteps';

const S = strings.today;

function DayHeader({ todayISO, dateISO, day, now }: { todayISO: string; dateISO: string; day: { blocks: EngineBlock[]; skipped: CalEvent[] }; now: Date }) {
  const events = useRows('events');
  const ideas = useRows('ideas');
  const { done, total } = dayProgress(daySteps(day.blocks, events.data ?? [], day.skipped, now), ideas.data ?? [], todayISO);
  const show = dateISO === todayISO && ideas.data && total > 0;
  return (
    <header className="space-y-3">
      <div className="flex min-h-11 items-center gap-2">
        <h1 className="flex-1 text-[22px] font-bold">{new Intl.DateTimeFormat('ar', { weekday: 'long' }).format(new Date(`${dateISO}T12:00:00`))}</h1>
        {show && <span role="status" className="text-[13px] text-muted tabular-nums">{DAY_STEPS.progress(done, total)}</span>}
        <Link to="/settings" className="flex min-h-11 items-center rounded-xl bg-surface px-3 text-[13px]">{SHELL.settings}</Link>
      </div>
      {show && <div className="h-2 rounded-full bg-track" aria-hidden><div className="h-full rounded-full bg-brand" style={{ width: `${(done / total) * 100}%` }} /></div>}
    </header>
  );
}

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
  const logger = useLogActivity();
  const timer = useTimer();
  const [picker, setPicker] = useState<string | null>(null);
  const [stopped, setStopped] = useState<StopResult | null>(null);
  const occurrence = useOccurrence(dateISO, day.prayer, day.settings);

  const [formState, setFormState] = useState<null | { event?: CalEvent; block?: ResolvedBlock }>(null);
  const [started, setStarted] = useState<Set<string>>(new Set());
  const [failedKey, setFailedKey] = useState<string | null>(null);
  const [occModal, setOccModal] = useState<null | { mode: 'times' | 'dayOnly'; block: EngineBlock; routineId: string }>(null);
  const [occError, setOccError] = useState<{ key: string; msg: string } | null>(null);
  const [showAll, setShowAll] = useState(false);
  const full = !isToday || showAll;

  // /today?new=1 (the (+) menu): open the existing event form once, then drop `new` from the address.
  useEffect(() => {
    const next = consumeNewParam(params);
    if (!next) return;
    setFormState({});
    setParams(next, { replace: true });
  }, [params, setParams]);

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

  // Phase 3 rule S: an anchored bedtime (prayer + offset) moves with the day's prayer times; the engine already used it for the day window.
  const anchoredBedtime = day.settings.bedtime_prayer && day.prayer ? formatClock(day.dayEnd) : null;
  const bedtime = anchoredBedtime ?? (/^([01]?\d|2[0-3]):[0-5]\d$/.test(day.settings.target_bedtime ?? '') ? (day.settings.target_bedtime as string).padStart(5, '0') : null);
  const timeline = useMemo(() => buildTimeline(day.blocks, day.gaps), [day.blocks, day.gaps]);
  const totals = useMemo(() => dayTotals(day.blocks, day.gaps), [day.blocks, day.gaps]);

  const start = async (key: string, s: Suggestion) => {
    setFailedKey(null);
    try {
      await logger.log({ goalId: s.goalId, title: s.title, domain: s.domain, minutes: s.minutes });
      setStarted((p) => new Set(p).add(key));
    } catch { setFailedKey(key); }
  };

  // §4 / §2 per-date actions: the engine builds the event, we only save it (an existing occurrence of that date is updated).
  const doOccurrence = async (key: string, routineId: string, action: OccurrenceAction): Promise<boolean> => {
    setOccError(null);
    const routine = routineById.get(routineId);
    if (!routine) return false;
    const res = await occurrence.run(routine, action);
    if (!res.ok) { setOccError({ key, msg: occ.errors[res.error] }); return false; }
    return true;
  };

  // `now` (round D, habit rule) is passed as a plain variable so this compiles before and after Member 3 adds it to the input type.
  const suggestionInput = (gapMin: number, usableMin: number) => ({ gapMin, usableMin, goals, activities: weekDone, weekStartISO, now: new Date() });

  if (day.isLoading) return <Spinner />;

  const StartButton = ({ k, s }: { k: string; s: Suggestion }) => (
    <Button className="shrink-0 !px-3 !py-1" disabled={started.has(k) || logger.isPending} onClick={() => void start(k, s)}>
      {started.has(k) ? strings.gap.started : strings.gap.start}
    </Button>
  );

  const renderItem = (item: TimelineItem) => {
    if (item.type === 'gap') {
      const g = item.gap;
      const rem = isToday ? gapRemaining(g, now, day.settings.safety_margin_pct) : { minutes: g.minutes, usableMinutes: g.usableMinutes, inProgress: false };
      const past = isToday && rem === null;
      const suggestions = rem && isToday
        ? safeSuggest(suggestionInput(rem.usableMinutes, rem.usableMinutes))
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
                    <li key={k} className="flex flex-wrap items-center gap-2 rounded-lg bg-white p-2 shadow-sm">
                      <div className="min-w-0 flex-1">
                        <div className="truncate text-sm font-medium">{s.title} · {formatDuration(s.minutes)}</div>
                        <div className="truncate text-xs text-muted">{s.reason}</div>
                        {failedKey === k && <div role="alert" className="text-xs text-red-600">{strings.gap.startFailed}</div>}
                      </div>
                      <div className="flex shrink-0 gap-1.5">
                        <Button variant="ghost" className="!px-3 !py-1 border border-brand/30" onClick={() => setPicker(picker === k ? null : k)}>{TIMER.start.open}</Button>
                        <Button className="!px-3 !py-1" disabled={started.has(k) || logger.isPending} onClick={() => void start(k, s)}>
                          {started.has(k) ? strings.gap.started : TIMER.start.quick}
                        </Button>
                      </div>
                      {picker === k && rem && (
                        <div className="basis-full">
                          <StartPicker usableMin={rem.usableMinutes} running={!!timer.session} onClose={() => setPicker(null)}
                            onStart={(i) => { timer.start({ ...i, goal: { goalId: s.goalId, title: s.title, domain: s.domain } }); setStopped(null); setPicker(null); }} />
                        </div>
                      )}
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

    const b = item.block as EngineBlock; // same object the engine produced (buildTimeline keeps the reference)
    const routine = b.routineId ? routineById.get(b.routineId) : undefined;
    const event = b.eventId ? eventById.get(b.eventId) : undefined;
    const color = (!event && routine?.color) || BLOCK_KIND_COLORS[b.kind];
    const mins = Math.round((new Date(b.end).getTime() - new Date(b.start).getTime()) / 60000);
    const place = b.placeId ? placeById.get(b.placeId) : undefined;
    const companion = b.kind === 'commute' && b.companionGoalId ? goalById.get(b.companionGoalId) : undefined;
    const bk = `b-${b.routineId ?? ''}-${b.eventId ?? ''}-${b.start}`;
    const avail = routine ? availableActions(dateISO, todayISO, event?.status) : null;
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
            {(b.isActual || b.plannedEnd) && (
              <div className="mt-0.5 flex flex-wrap items-center gap-2 text-xs text-muted">
                {b.isActual && <span className="rounded-full bg-brand-light px-2 py-0.5 text-brand-dark">{occ.block.actual}</span>}
                {!b.isActual && b.plannedEnd && <span dir="auto">{occ.block.plannedAverage(formatClock(b.plannedEnd), formatClock(b.end))}</span>}
              </div>
            )}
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
            {routine && avail && (avail.finishNow || avail.editTimes || avail.skip || avail.dayOnly) && (
              <div className="mt-2 flex flex-wrap gap-1.5">
                {avail.finishNow && <Button className="!px-2.5 !py-1 !text-xs" disabled={occurrence.isPending} onClick={() => void doOccurrence(bk, routine.id, { type: 'finishNow', now: new Date() })}><CheckCheck size={14} className="me-1 inline" />{occ.actions.finishNow}</Button>}
                {avail.editTimes && <Button variant="ghost" className="!px-2.5 !py-1 !text-xs border border-brand/30" onClick={() => { setOccError(null); setOccModal({ mode: 'times', block: b, routineId: routine.id }); }}><Timer size={14} className="me-1 inline" />{occ.actions.editTimes}</Button>}
                {avail.dayOnly && <Button variant="ghost" className="!px-2.5 !py-1 !text-xs border border-brand/30" onClick={() => { setOccError(null); setOccModal({ mode: 'dayOnly', block: b, routineId: routine.id }); }}><CalendarClock size={14} className="me-1 inline" />{occ.actions.dayOnly}</Button>}
                {avail.skip && <Button variant="ghost" className="!px-2.5 !py-1 !text-xs border border-red-200 !text-red-700" disabled={occurrence.isPending} onClick={() => void doOccurrence(bk, routine.id, { type: 'skip' })}><SkipForward size={14} className="me-1 inline" />{occ.actions.skipDay}</Button>}
              </div>
            )}
            {occError?.key === bk && <div role="alert" className="mt-1 text-xs text-red-600">{occError.msg}</div>}
          </div>
          <div className="flex shrink-0 flex-col items-end gap-1">
            {event ? (
              <button aria-label={strings.block.editEvent} title={strings.block.editEvent} onClick={() => setFormState({ event })} className="rounded-lg p-1.5 text-muted hover:bg-slate-100"><Pencil size={16} /></button>
            ) : null}
          </div>
        </div>
      </li>
    );
  };

  return (
    <div className="space-y-4">
      <DayHeader todayISO={todayISO} dateISO={dateISO} day={day} now={now} />

      {timeline.length > 0 && (
        <DayDial
          items={[...day.blocks, ...day.gaps.map((g) => ({ ...g, title: S.free, kind: 'free' }))]}
          now={isToday ? now : null} dayStart={day.dayStart} centerLabel={formatDayLabel(dateISO, { short: true })} label={S.dayBar}
        />
      )}

      <TimerCard timer={timer} onStopped={setStopped} />
      {!timer.session && stopped?.ok && stopped.minutes > 0 && <p role="status" className="rounded-xl bg-brand-light px-3 py-2 text-sm text-brand-dark">{TIMER.logged(formatDuration(stopped.minutes))}</p>}

      {isToday && (
        <>
          <NowAndNextCard day={day} now={now} settings={day.settings}>
            <NowActions todayISO={todayISO} day={day} now={now} />
            <LateShiftPanel todayISO={todayISO} day={day} />
          </NowAndNextCard>
          <WhatNow todayISO={todayISO} gaps={day.gaps} marginPct={day.settings.safety_margin_pct} now={now} timer={timer}
            suggest={(n) => safeSuggest(suggestionInput(n, n))} />
          <FieldQuestionPanel todayISO={todayISO} day={day} now={now} />
          <MomentTasks todayISO={todayISO} day={day} now={now} />
          <DayRoutine day={day} now={now} onShowAll={full ? undefined : () => setShowAll(true)} />
          <StepsTodayCard todayISO={todayISO} />
          <HabitsTodaySection todayISO={todayISO} />
          <DayTasksPanel todayISO={todayISO} />
        </>
      )}

      {day.prayerUnavailable && <p role="status" className="rounded-xl bg-amber-50 px-3 py-2 text-sm text-amber-800">{S.prayerUnavailable}</p>}

      {isToday && <NeedsYou todayISO={todayISO} hidden={full} />}

      {full ? (
        <>
        <div className="flex items-center justify-between gap-2">
          <div className="flex items-center gap-1">
            <button aria-label={S.prevDay} onClick={() => go(addDaysISO(dateISO, -1))} className="flex h-11 w-11 items-center justify-center rounded-xl"><ChevronRight size={20} /></button>
            <button aria-label={S.nextDay} onClick={() => go(addDaysISO(dateISO, 1))} className="flex h-11 w-11 items-center justify-center rounded-xl"><ChevronLeft size={20} /></button>
            {!isToday && <Button variant="ghost" onClick={() => go(todayISO)}>{S.todayBtn}</Button>}
          </div>
          <div className="font-medium">{formatDayLabel(dateISO)}</div>
          <Button onClick={() => setFormState({})}><Plus size={16} className="me-1 inline" />{S.addEvent}</Button>
        </div>
        <PrayerStrip dateISO={dateISO} />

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
          <ol className="space-y-2">{timeline.map(renderItem)}</ol>
        )}

        {isToday && <QuranTodayCard todayISO={todayISO} />}
        {isToday && <UpcomingTasks todayISO={todayISO} now={now} />}

        {day.skipped.length > 0 && (
          <section aria-label={tk.skippedTitle} className="rounded-xl border border-dashed border-slate-200 p-3" data-testid="skipped-events">
            <div className="text-sm font-medium">{tk.skippedTitle}</div>
            <div className="mb-1 text-xs text-muted">{tk.skippedHint}</div>
            <ul className="space-y-1">
              {day.skipped.map((e) => (
                <li key={e.id} className="flex items-center gap-2 text-sm text-muted">
                  <span className="line-through">{e.title}</span>
                  <span className="text-xs tabular-nums" dir="ltr">{formatClock(e.starts_at)} – {formatClock(e.ends_at)}</span>
                  <button aria-label={strings.block.editEvent} title={strings.block.editEvent} onClick={() => setFormState({ event: e })} className="ms-auto rounded-lg p-1 hover:bg-slate-100"><Pencil size={14} /></button>
                </li>
              ))}
            </ul>
          </section>
        )}

        {bedtime && (
          <div className="flex items-center gap-2 rounded-xl bg-indigo-50 px-3 py-2 text-sm text-indigo-900" role="note">
            <Moon size={16} aria-hidden />
            <span className="font-medium">{S.bedtime}</span>
            <span className="tabular-nums" dir="ltr">{bedtime}</span>
          </div>
        )}

        <div className="text-center"><Link to="/routines" className="text-sm text-brand hover:underline">{S.manageRoutines}</Link></div>
        {isToday && <div className="text-center"><Button variant="ghost" className="min-h-11" onClick={() => setShowAll(false)}>{S.showLess}</Button></div>}
        </>
      ) : (
        <Button variant="ghost" className="min-h-11 w-full !bg-fill !text-ink" onClick={() => setShowAll(true)}>{S.showAll}</Button>
      )}

      {formState && <EventForm dateISO={dateISO} event={formState.event} fromBlock={formState.block} onClose={() => setFormState(null)} />}
      {occModal && (
        <OccurrenceModal
          mode={occModal.mode} title={occModal.block.title} initial={defaultTimes(occModal.block)} busy={occurrence.isPending}
          error={occError?.key === 'modal' ? occError.msg : null}
          onClose={() => setOccModal(null)}
          onSubmit={async (st, en) => { if (await doOccurrence('modal', occModal.routineId, occModal.mode === 'times' ? { type: 'editTimes', start: st, end: en } : { type: 'dayOnly', start: st, end: en })) setOccModal(null); }}
        />
      )}
    </div>
  );
}
