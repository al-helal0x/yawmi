// OWNER: Member 2 — create / edit a routine template (all `routines` fields).
// Phase 3 (half B1): ONE routine over many weekdays, "all days" vs "this weekday only" (writes day_overrides[w]),
// trip route + margin, and the learning switch. No scheduling maths here: everything comes from the engine (`engine/phase3`).
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useMemo, useRef, useState, type FormEvent } from 'react';
import { Button, Input } from '@/shared/ui';
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { useUpdateRow } from './useUpdateRow';
import type { Routine } from '@/shared/types/entities';
import { BlockKindLabelAr, BlockKindValues, PrayerNameLabelAr, PrayerNameValues } from '@/shared/types/enums';
import { BLOCK_KIND_COLORS } from '@/shared/types/enums';
import { useUserSettings } from '@/features/settings/useSettings';
import Modal from './Modal';
import { Field, Select, Toggle } from './formControls';
import { WEEKDAY_AR } from './format';
import {
  daysWithoutPrevious, draftForWeekday, draftFromRoutine, draftToDayOverrides, draftToPayload, droppedOverrideDays, emptyDraft, nextSortOrder,
  validateDraft, type RoutineDraft,
} from './routineDraft';
import { ALL_DAYS_MASK, clearDayOverride, hasDayOverride, maskToDays, routineDays } from './engine/phase3';
import {
  LEG_SIDES, legDayOverrides, legIdsOf, legPayload, legsDayDraft, legsOf, prefillTripMinutes, routineRow, tripsDraftFromRows, validateLegsDay, validateTrips, withoutLegs,
  type LegDraft, type LegSide, type LegsDayDraft, type TripsDraft,
} from './routineTrips';
import { strings } from './strings';
import { p3 } from './strings.routinesP3';

const S = strings.routineForm;
const T = p3.form;
const TR = p3.trips;
const PALETTE = ['#2563eb', '#7c3aed', '#0f766e', '#16a34a', '#f59e0b', '#ea580c', '#dc2626', '#db2777', '#64748b'];

export interface RoutineFormProps {
  routine?: Routine;
  /** Pre-filled fields of a NEW routine (round E: the answer «something outside the routines» offers to add it). */
  initial?: Partial<RoutineDraft>;
  /** Weekday preselected for a NEW routine (ISO 1..7). */
  defaultDay: number;
  onClose: () => void;
  /** Initial scope when editing: 'all' edits the base fields, 'dayOnly' edits `day_overrides[weekday]`. Default 'all'. */
  mode?: 'all' | 'dayOnly';
  /** ISO weekday (1..7) for 'dayOnly'. Defaults to `defaultDay`. */
  weekday?: number;
  /** Called after a successful save (the form closes itself right after via `onClose`). */
  onSaved?: () => void;
}

function PrayerOffset({ prefix, d, set, err }: { prefix: 'start' | 'end'; d: RoutineDraft; set: (p: Partial<RoutineDraft>) => void; err?: string }) {
  const k = (s: string) => `${prefix}_${s}` as keyof RoutineDraft;
  return (
    <div className="grid grid-cols-3 gap-2">
      <Field label={S.prayer}>
        <Select value={d[k('prayer')] as string} onChange={(e) => set({ [k('prayer')]: e.target.value } as Partial<RoutineDraft>)}>
          {PrayerNameValues.map((p) => <option key={p} value={p}>{PrayerNameLabelAr[p]}</option>)}
        </Select>
      </Field>
      <Field label={S.offsetDir}>
        <Select value={d[k('dir')] as string} onChange={(e) => set({ [k('dir')]: e.target.value } as Partial<RoutineDraft>)}>
          <option value="after">{S.after}</option>
          <option value="before">{S.before}</option>
        </Select>
      </Field>
      <Field label={S.offsetMin} error={err}>
        <Input type="number" inputMode="numeric" min={0} max={600} dir="ltr" value={d[k('offset')] as string} onChange={(e) => set({ [k('offset')]: e.target.value } as Partial<RoutineDraft>)} />
      </Field>
    </div>
  );
}

export default function RoutineForm({ routine, defaultDay, onClose, mode = 'all', weekday, onSaved, initial }: RoutineFormProps) {
  const { settings } = useUserSettings();
  const dow = weekday ?? defaultDay;
  // "this weekday only" needs an existing routine that runs on that weekday.
  const canDayOnly = !!routine && routineDays(routine).includes(dow);
  const [scope, setScope] = useState<'all' | 'dayOnly'>(mode === 'dayOnly' && canDayOnly ? 'dayOnly' : 'all');
  // One draft per scope, so switching back and forth never loses what was typed.
  const opened = useOpenedRev(routine);
  const [dAll, setDAll] = useState<RoutineDraft>(() => (routine ? draftFromRoutine(routine) : { ...emptyDraft(defaultDay), ...initial }));
  const [dDay, setDDay] = useState<RoutineDraft>(() => (routine && canDayOnly ? draftForWeekday(routine, dow) : emptyDraft(dow)));
  const [errors, setErrors] = useState<ReturnType<typeof validateDraft>>({});
  const [failed, setFailed] = useState(false);
  const [tripsFailed, setTripsFailed] = useState(false);
  const routines = useRows('routines');
  const places = useRows('places');
  const goals = useRows('goals');
  const tripsQ = useRows('trips'); // rule P reads the recorded trips through the data layer only (no import from another feature)
  const upsert = useUpsertRow('routines');
  const softDelete = useSoftDelete('routines');
  const patchRow = useUpdateRow('routines'); // existing row, some columns: UPDATE ... WHERE id (a partial upsert can fail on NOT NULL)
  // Rule T: the routine and its two legs are saved together. Ids are fixed up front, so a retry after a partial failure upserts the same rows.
  const [mainId] = useState(() => routine?.id ?? crypto.randomUUID());
  const [newLegIds] = useState<Record<LegSide, string>>(() => ({ before: crypto.randomUUID(), after: crypto.randomUUID() }));
  const sortUsed = useRef<number | null>(null);
  const [trips, setTrips] = useState<TripsDraft>(() => tripsDraftFromRows(routines.data ?? [], routine?.id));
  const [tripErrors, setTripErrors] = useState<ReturnType<typeof validateTrips>>({});
  const [dayErrors, setDayErrors] = useState<ReturnType<typeof validateLegsDay>>({});
  const [legsDay, setLegsDay] = useState<LegsDayDraft>(() => (routine ? legsDayDraft(routines.data ?? [], routine.id, dow) : { before: { noTripToday: false, duration: '' }, after: { noTripToday: false, duration: '' } }));

  const dayOnly = scope === 'dayOnly';
  const d = dayOnly ? dDay : dAll;
  const set = (p: Partial<RoutineDraft>) => (dayOnly ? setDDay : setDAll)((x) => ({ ...x, ...p }));

  const weekOrder = useMemo(() => Array.from({ length: 7 }, (_, i) => ((settings.week_start_day - 1 + i) % 7) + 1), [settings.week_start_day]);
  const placeList = places.data ?? [];
  const everyRow = routines.data ?? [];
  const all = useMemo(() => withoutLegs(everyRow), [everyRow]); // legs are not routines of the list: they never count for ordering or `after_previous`
  const existingLegs = useMemo(() => legsOf(everyRow, mainId), [everyRow, mainId]);
  const placeNameOf = (id: string) => placeList.find((p) => p.id === id)?.name;
  const tripsAllowed = d.kind !== 'commute';
  // Rule P: while the owner has not typed a duration, the shown value is the prefill of that pair (routine place ↔ chosen place).
  const prefill = useMemo(() => {
    const ignore = [mainId];
    const mine = dAll.place_id;
    return {
      before: prefillTripMinutes(trips.before.place_id || null, mine || null, everyRow, tripsQ.data ?? [], ignore),
      after: prefillTripMinutes(mine || null, trips.after.place_id || null, everyRow, tripsQ.data ?? [], ignore),
    } as Record<LegSide, number | null>;
  }, [trips.before.place_id, trips.after.place_id, dAll.place_id, everyRow, tripsQ.data, mainId]);
  const shownDuration = (s: LegSide) => (trips[s].durationTouched ? trips[s].duration : prefill[s] != null ? String(prefill[s]) : '');
  const setLeg = (s: LegSide, p: Partial<LegDraft>) => setTrips((t) => ({ ...t, [s]: { ...t[s], ...p } }));
  const toggleLeg = (s: LegSide, on: boolean) => setTrips((t) => {
    const other: LegSide = s === 'before' ? 'after' : 'before';
    // Convenience: the return trip usually goes back to where the outbound trip started (and vice versa).
    const place = t[s].place_id || (on ? t[other].place_id : '');
    return { ...t, [s]: { ...t[s], enabled: on, place_id: place } };
  });
  const noPrevDays = useMemo(() => (d.start_mode === 'after_previous' && !dayOnly ? daysWithoutPrevious(all, d, routine) : []), [all, d, routine, dayOnly]);
  const dropped = useMemo(() => (dayOnly ? [] : droppedOverrideDays(routine, d.days)), [dayOnly, routine, d.days]);
  const names = (days: number[]) => days.map((n) => WEEKDAY_AR[n]).join('، ');

  const toggleDay = (n: number) => set({ days: d.days.includes(n) ? d.days.filter((x) => x !== n) : [...d.days, n] });
  const allSelected = d.days.length === 7;

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    const errs = validateDraft(d, { scope });
    setErrors(errs);
    setFailed(false);
    setTripsFailed(false);
    // The legs are validated with the durations the owner SEES (typed value, or the rule-P prefill).
    const effTrips: TripsDraft = {
      before: { ...trips.before, duration: shownDuration('before'), enabled: trips.before.enabled && tripsAllowed },
      after: { ...trips.after, duration: shownDuration('after'), enabled: trips.after.enabled && tripsAllowed },
    };
    const tErrs = dayOnly ? {} : validateTrips(effTrips, d.place_id);
    const dErrs = dayOnly ? validateLegsDay(legsDay) : {};
    setTripErrors(tErrs);
    setDayErrors(dErrs);
    if (Object.keys(errs).length || Object.keys(tErrs).length || Object.keys(dErrs).length) return;
    let mainSaved = false;
    try {
      if (dayOnly && routine) {
        await patchRow.mutateAsync({ ...opened, id: routine.id, patch: { day_overrides: draftToDayOverrides(d, routine, dow) } });
        mainSaved = true;
        // «لا رحلة عودة اليوم» / «مدة مختلفة اليوم»: written on the legs themselves (only `active` + `duration_min` are honoured there).
        for (const s of LEG_SIDES) {
          const leg = existingLegs[s];
          if (!leg) continue;
          const next = legDayOverrides(leg, dow, legsDay[s]);
          if (JSON.stringify(next) !== JSON.stringify(leg.day_overrides ?? {})) await patchRow.mutateAsync({ id: leg.id, patch: { day_overrides: next } });
        }
      } else {
        const lowest = Math.min(...d.days);
        const keepsSort = routine && routineDays(routine).includes(lowest) && Math.min(...routineDays(routine)) === lowest;
        sortUsed.current ??= keepsSort ? routine.sort_order : nextSortOrder(all.filter((r) => r.id !== mainId), lowest);
        const payload = draftToPayload(d, sortUsed.current, routine);
        await upsert.mutateAsync({ ...opened, id: mainId, ...payload });
        mainSaved = true;
        const kept = new Set<string>();
        for (const s of LEG_SIDES) {
          const l = effTrips[s];
          const cur = existingLegs[s];
          if (!l.enabled) continue;
          const id = cur?.id ?? newLegIds[s];
          kept.add(id);
          await upsert.mutateAsync({
            id,
            ...legPayload(s, l, {
              anchorId: mainId, anchorTitle: payload.title, anchorPlaceId: d.place_id, anchorDay: payload.day_of_week, anchorSortOrder: sortUsed.current,
              placeName: placeNameOf, current: cur,
            }),
          });
        }
        // switched off (or the routine became a commute, or duplicated rows): the leg is soft-deleted, never left orphaned
        for (const id of legIdsOf(everyRow, mainId)) if (!kept.has(id)) await softDelete.mutateAsync(id);
      }
      onSaved?.();
      onClose();
    } catch { if (mainSaved && !dayOnly) setTripsFailed(true); else setFailed(true); }
  };

  const resetDay = async () => {
    if (!routine) return;
    setFailed(false);
    try {
      await patchRow.mutateAsync({ id: routine.id, patch: { day_overrides: clearDayOverride(routine.day_overrides, dow) } });
      onSaved?.();
      onClose();
    } catch { setFailed(true); }
  };

  const showDefaultMargin = settings.trip_margin_min;
  const title = routine ? S.editTitle : S.addTitle;

  return (
    <Modal title={title} onClose={onClose}>
      <form onSubmit={submit} className="space-y-4" noValidate>
        {canDayOnly && routineDays(routine!).length > 1 && (
          <div role="radiogroup" aria-label={T.scope} className="flex gap-1 rounded-xl bg-canvas p-1">
            {([['all', T.scopeAll], ['dayOnly', T.scopeDay(WEEKDAY_AR[dow])]] as const).map(([v, label]) => (
              <button key={v} type="button" role="radio" aria-checked={scope === v} onClick={() => { setScope(v); setErrors({}); }}
                className={`flex-1 rounded-lg px-3 py-1.5 text-sm transition ${scope === v ? 'bg-brand text-white' : 'text-ink hover:bg-brand-light'}`}>{label}</button>
            ))}
          </div>
        )}
        {dayOnly && (
          <p role="status" className="rounded-lg bg-brand-light px-3 py-2 text-xs">
            {T.dayOnlyIntro(WEEKDAY_AR[dow])}{routine && hasDayOverride(routine, dow) ? ` ${T.dayOnlyHasOverride}.` : ''}
          </p>
        )}

        <Input label={S.title} placeholder={S.titlePlaceholder} value={d.title} onChange={(e) => set({ title: e.target.value })} autoFocus />
        {errors.title && <p role="alert" className="-mt-3 text-xs text-red-600">{errors.title}</p>}

        {!dayOnly && (
          <>
            <Field label={S.kind}>
              <Select value={d.kind} onChange={(e) => set({ kind: e.target.value as RoutineDraft['kind'] })}>
                {BlockKindValues.map((k) => <option key={k} value={k}>{BlockKindLabelAr[k]}</option>)}
              </Select>
            </Field>

            <fieldset className="space-y-2">
              <legend className="mb-1 flex w-full items-center justify-between text-sm">
                <span className="font-medium">{T.days}</span>
                <button type="button" className="text-xs text-brand" onClick={() => set({ days: allSelected ? [d.days[0] ?? defaultDay] : maskToDays(ALL_DAYS_MASK) })}>
                  {allSelected ? T.scopeDay(WEEKDAY_AR[d.days[0] ?? defaultDay]) : T.everyDay}
                </button>
              </legend>
              <div className="flex flex-wrap gap-1.5">
                {weekOrder.map((n) => (
                  <button key={n} type="button" aria-pressed={d.days.includes(n)} onClick={() => toggleDay(n)}
                    className={`rounded-full border px-3 py-1.5 text-sm transition ${d.days.includes(n) ? 'border-brand bg-brand text-white' : 'border-slate-200 bg-white text-ink hover:bg-brand-light'}`}>
                    {WEEKDAY_AR[n]}
                  </button>
                ))}
              </div>
              <p className="text-xs text-muted">{T.daysHint}</p>
              {errors.days && <p role="alert" className="text-xs text-red-600">{errors.days}</p>}
              {dropped.length > 0 && <p role="status" className="rounded-lg bg-amber-50 px-3 py-2 text-xs text-amber-800">{T.droppedOverrides(names(dropped))}</p>}
            </fieldset>
          </>
        )}

        <fieldset className="space-y-2 rounded-xl border border-slate-100 p-3">
          <legend className="px-1 text-sm font-medium">{S.startMode}</legend>
          <Select aria-label={S.startMode} value={d.start_mode} onChange={(e) => set({ start_mode: e.target.value as RoutineDraft['start_mode'] })}>
            <option value="fixed">{S.startFixed}</option>
            <option value="prayer_relative">{S.startPrayer}</option>
            <option value="after_previous">{S.startAfterPrev}</option>
          </Select>
          {d.start_mode === 'fixed' && (
            <Field label={S.time} error={errors.start_time}>
              <Input type="time" dir="ltr" value={d.start_time} onChange={(e) => set({ start_time: e.target.value })} />
            </Field>
          )}
          {d.start_mode === 'prayer_relative' && <PrayerOffset prefix="start" d={d} set={set} err={errors.start_offset} />}
          {noPrevDays.length > 0 && (
            <p role="status" className="rounded-lg bg-amber-50 px-3 py-2 text-xs text-amber-800">
              {noPrevDays.length === d.days.length && d.days.length === 1 ? S.warnNoPrevious : T.warnNoPreviousDays(names(noPrevDays))}
            </p>
          )}
        </fieldset>

        <fieldset className="space-y-2 rounded-xl border border-slate-100 p-3">
          <legend className="px-1 text-sm font-medium">{S.endMode}</legend>
          <Select aria-label={S.endMode} value={d.end_mode} onChange={(e) => set({ end_mode: e.target.value as RoutineDraft['end_mode'] })}>
            <option value="duration">{S.endDuration}</option>
            <option value="fixed">{S.endFixed}</option>
            <option value="prayer_relative">{S.endPrayer}</option>
          </Select>
          {d.end_mode === 'duration' && (
            <Field label={S.duration} error={errors.duration_min}>
              <Input type="number" inputMode="numeric" min={1} dir="ltr" value={d.duration_min} onChange={(e) => set({ duration_min: e.target.value })} />
            </Field>
          )}
          {d.end_mode === 'fixed' && (
            <Field label={S.time} error={errors.end_time} hint={S.midnightHint}>
              <Input type="time" dir="ltr" value={d.end_time} onChange={(e) => set({ end_time: e.target.value })} />
            </Field>
          )}
          {d.end_mode === 'prayer_relative' && <PrayerOffset prefix="end" d={d} set={set} err={errors.end_offset} />}
        </fieldset>

        {!dayOnly && d.kind === 'commute' && (
          <fieldset className="space-y-2 rounded-xl border border-slate-100 p-3">
            <legend className="px-1 text-sm font-medium">{T.tripSection}</legend>
            <div className="grid grid-cols-2 gap-2">
              <Field label={T.from}>
                <Select value={d.from_place_id} onChange={(e) => set({ from_place_id: e.target.value })}>
                  <option value="">{T.noPlace}</option>
                  {placeList.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
                </Select>
              </Field>
              <Field label={T.to}>
                <Select value={d.to_place_id} onChange={(e) => set({ to_place_id: e.target.value })}>
                  <option value="">{T.noPlace}</option>
                  {placeList.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
                </Select>
              </Field>
            </div>
            {errors.route ? <p role="alert" className="text-xs text-red-600">{errors.route}</p> : <p className="text-xs text-muted">{T.routeHint}</p>}
            <Field label={T.margin} error={errors.margin} hint={T.marginHint}>
              <Input type="number" inputMode="numeric" min={0} max={60} dir="ltr" placeholder={T.marginPlaceholder(showDefaultMargin)} value={d.margin} onChange={(e) => set({ margin: e.target.value })} />
            </Field>
          </fieldset>
        )}

        {!dayOnly && (
          <>
            <div className="grid grid-cols-2 gap-2">
              <Field label={S.place}>
                <Select value={d.place_id} onChange={(e) => set({ place_id: e.target.value })}>
                  <option value="">{S.noPlace}</option>
                  {placeList.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
                </Select>
              </Field>
              <Field label={S.companionGoal}>
                <Select value={d.companion_goal_id} onChange={(e) => set({ companion_goal_id: e.target.value })}>
                  <option value="">{S.noGoal}</option>
                  {(goals.data ?? []).filter((g) => g.active).map((g) => <option key={g.id} value={g.id}>{g.title}</option>)}
                </Select>
              </Field>
            </div>

            <div>
              <span className="mb-1 block text-sm text-muted">{S.color}</span>
              <div className="flex flex-wrap items-center gap-2">
                <button type="button" onClick={() => set({ color: '' })} aria-pressed={d.color === ''}
                  className={`rounded-full border px-3 py-1 text-xs ${d.color === '' ? 'border-brand bg-brand-light' : 'border-slate-200'}`}>
                  <span className="me-1 inline-block h-2.5 w-2.5 rounded-full align-middle" style={{ background: BLOCK_KIND_COLORS[d.kind] }} />{S.defaultColor}
                </button>
                {PALETTE.map((c) => (
                  <button key={c} type="button" aria-label={c} aria-pressed={d.color === c} onClick={() => set({ color: c })}
                    className={`h-7 w-7 rounded-full border-2 ${d.color === c ? 'border-ink' : 'border-transparent'}`} style={{ background: c }} />
                ))}
              </div>
            </div>

            <div className="space-y-1">
              <Toggle checked={d.learn} onChange={(v) => set({ learn: v })} label={T.learn} />
              <p className="ps-6 text-xs text-muted">{T.learnHint}</p>
            </div>
          </>
        )}

        {!dayOnly && tripsAllowed && (
          <fieldset className="space-y-3 rounded-xl border border-slate-100 p-3" data-testid="trips-section">
            <legend className="px-1 text-sm font-medium">{TR.section}</legend>
            <p className="text-xs text-muted">{TR.hint}</p>
            {!d.place_id ? (
              <p role="status" className="rounded-lg bg-amber-50 px-3 py-2 text-xs text-amber-800">{TR.needPlace}</p>
            ) : (
              <p className="text-xs text-muted">{TR.routinePlace(placeNameOf(d.place_id) ?? TR.routinePlaceFallback)}</p>
            )}
            {LEG_SIDES.map((s) => {
              const l = trips[s];
              const before = s === 'before';
              const shown = shownDuration(s);
              const perr = tripErrors[`${s}_place`], derr = tripErrors[`${s}_duration`], merr = tripErrors[`${s}_margin`];
              return (
                <div key={s} className="space-y-2 rounded-lg bg-canvas p-2.5" data-testid={`trip-${s}`}>
                  <Toggle checked={l.enabled} onChange={(v) => toggleLeg(s, v)} label={before ? TR.to : TR.back} />
                  {l.enabled && (
                    <div className="space-y-2">
                      <Field label={before ? TR.fromPlace : TR.toPlace} error={perr ? TR.errors[perr as keyof typeof TR.errors] : undefined}>
                        <Select value={l.place_id} onChange={(e) => setLeg(s, { place_id: e.target.value })}>
                          <option value="">{TR.pickPlace}</option>
                          {placeList.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
                        </Select>
                      </Field>
                      <div className="grid grid-cols-2 gap-2">
                        <Field label={TR.duration} error={derr ? TR.errors[derr as keyof typeof TR.errors] : undefined}>
                          <Input type="number" inputMode="numeric" min={1} max={1440} dir="ltr" value={shown}
                            onChange={(e) => setLeg(s, { duration: e.target.value, durationTouched: true })} />
                        </Field>
                        <Field label={TR.margin} error={merr ? TR.errors[merr as keyof typeof TR.errors] : undefined}>
                          <Input type="number" inputMode="numeric" min={0} max={60} dir="ltr" placeholder={TR.marginPlaceholder(showDefaultMargin)}
                            value={l.margin} onChange={(e) => setLeg(s, { margin: e.target.value })} />
                        </Field>
                      </div>
                      {!l.durationTouched && (prefill[s] != null
                        ? <p className="text-xs text-muted" data-testid={`trip-${s}-prefill`}>{TR.prefilled(prefill[s] as number)}</p>
                        : l.place_id && d.place_id ? <p className="text-xs text-muted">{TR.noHistory}</p> : null)}
                    </div>
                  )}
                </div>
              );
            })}
          </fieldset>
        )}
        {!dayOnly && !tripsAllowed && (existingLegs.before || existingLegs.after) && (
          <p role="status" className="rounded-lg bg-amber-50 px-3 py-2 text-xs text-amber-800">{TR.commuteNote}</p>
        )}
        {dayOnly && routine && (existingLegs.before || existingLegs.after) && (
          <fieldset className="space-y-3 rounded-xl border border-slate-100 p-3" data-testid="trips-day-section">
            <legend className="px-1 text-sm font-medium">{TR.day.section}</legend>
            {LEG_SIDES.map((s) => {
              const leg = existingLegs[s];
              if (!leg) return null;
              const derr = dayErrors[`${s}_duration`];
              return (
                <div key={s} className="space-y-2 rounded-lg bg-canvas p-2.5" data-testid={`trip-day-${s}`}>
                  <div className="text-sm font-medium">{s === 'before' ? TR.to : TR.back}: <span className="text-muted">{leg.title}</span></div>
                  {s === 'after' && (
                    <div className="space-y-1">
                      <Toggle checked={legsDay.after.noTripToday} onChange={(v) => setLegsDay((x) => ({ ...x, after: { ...x.after, noTripToday: v } }))} label={TR.day.noReturn} />
                      <p className="ps-6 text-xs text-muted">{TR.day.noReturnHint}</p>
                    </div>
                  )}
                  {!(s === 'after' && legsDay.after.noTripToday) && (
                    <Field label={TR.day.otherDuration} error={derr ? TR.errors[derr as keyof typeof TR.errors] : undefined}>
                      <Input type="number" inputMode="numeric" min={1} max={1440} dir="ltr" placeholder={TR.day.otherDurationPlaceholder(leg.duration_min)}
                        value={legsDay[s].duration} onChange={(e) => setLegsDay((x) => ({ ...x, [s]: { ...x[s], duration: e.target.value } }))} />
                    </Field>
                  )}
                </div>
              );
            })}
          </fieldset>
        )}

        <Toggle checked={d.active} onChange={(v) => set({ active: v })} label={dayOnly ? T.dayOnlyActive : S.active} />

        {failed && <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{S.saveFailed}</p>}
        {tripsFailed && <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{TR.saveTripsFailed}</p>}
        <div className="flex items-center justify-end gap-2 pt-1">
          {dayOnly && routine && hasDayOverride(routine, dow) && (
            <Button type="button" variant="ghost" className="me-auto" onClick={resetDay} disabled={upsert.isPending || patchRow.isPending}>{T.dayOnlyReset}</Button>
          )}
          <Button type="button" variant="ghost" onClick={onClose}>{S.cancel}</Button>
          <Button type="submit" disabled={upsert.isPending || patchRow.isPending || softDelete.isPending}>{upsert.isPending || patchRow.isPending || softDelete.isPending ? S.saving : S.save}</Button>
        </div>
      </form>
    </Modal>
  );
}
