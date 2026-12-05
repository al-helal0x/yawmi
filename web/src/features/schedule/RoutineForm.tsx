// OWNER: Member 2 — create / edit a routine template (all `routines` fields).
// Phase 3 (half B1): ONE routine over many weekdays, "all days" vs "this weekday only" (writes day_overrides[w]),
// trip route + margin, and the learning switch. No scheduling maths here: everything comes from the engine (`engine/phase3`).
import { useMemo, useState, type FormEvent } from 'react';
import { Button, Input } from '@/shared/ui';
import { useRows, useUpsertRow } from '@/shared/lib/useTable';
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
import { strings } from './strings';
import { p3 } from './strings.routinesP3';

const S = strings.routineForm;
const T = p3.form;
const PALETTE = ['#2563eb', '#7c3aed', '#0f766e', '#16a34a', '#f59e0b', '#ea580c', '#dc2626', '#db2777', '#64748b'];

export interface RoutineFormProps {
  routine?: Routine;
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

export default function RoutineForm({ routine, defaultDay, onClose, mode = 'all', weekday, onSaved }: RoutineFormProps) {
  const { settings } = useUserSettings();
  const dow = weekday ?? defaultDay;
  // "this weekday only" needs an existing routine that runs on that weekday.
  const canDayOnly = !!routine && routineDays(routine).includes(dow);
  const [scope, setScope] = useState<'all' | 'dayOnly'>(mode === 'dayOnly' && canDayOnly ? 'dayOnly' : 'all');
  // One draft per scope, so switching back and forth never loses what was typed.
  const [dAll, setDAll] = useState<RoutineDraft>(() => (routine ? draftFromRoutine(routine) : emptyDraft(defaultDay)));
  const [dDay, setDDay] = useState<RoutineDraft>(() => (routine && canDayOnly ? draftForWeekday(routine, dow) : emptyDraft(dow)));
  const [errors, setErrors] = useState<ReturnType<typeof validateDraft>>({});
  const [failed, setFailed] = useState(false);
  const routines = useRows('routines');
  const places = useRows('places');
  const goals = useRows('goals');
  const upsert = useUpsertRow('routines');

  const dayOnly = scope === 'dayOnly';
  const d = dayOnly ? dDay : dAll;
  const set = (p: Partial<RoutineDraft>) => (dayOnly ? setDDay : setDAll)((x) => ({ ...x, ...p }));

  const weekOrder = useMemo(() => Array.from({ length: 7 }, (_, i) => ((settings.week_start_day - 1 + i) % 7) + 1), [settings.week_start_day]);
  const placeList = places.data ?? [];
  const all = routines.data ?? [];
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
    if (Object.keys(errs).length) return;
    try {
      if (dayOnly && routine) {
        await upsert.mutateAsync({ id: routine.id, day_overrides: draftToDayOverrides(d, routine, dow) });
      } else {
        const lowest = Math.min(...d.days);
        const keepsSort = routine && routineDays(routine).includes(lowest) && Math.min(...routineDays(routine)) === lowest;
        const sort = keepsSort ? routine.sort_order : nextSortOrder(all, lowest);
        await upsert.mutateAsync({ ...(routine ? { id: routine.id } : {}), ...draftToPayload(d, sort, routine) });
      }
      onSaved?.();
      onClose();
    } catch { setFailed(true); }
  };

  const resetDay = async () => {
    if (!routine) return;
    setFailed(false);
    try {
      await upsert.mutateAsync({ id: routine.id, day_overrides: clearDayOverride(routine.day_overrides, dow) });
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

        <Toggle checked={d.active} onChange={(v) => set({ active: v })} label={dayOnly ? T.dayOnlyActive : S.active} />

        {failed && <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{S.saveFailed}</p>}
        <div className="flex items-center justify-end gap-2 pt-1">
          {dayOnly && routine && hasDayOverride(routine, dow) && (
            <Button type="button" variant="ghost" className="me-auto" onClick={resetDay} disabled={upsert.isPending}>{T.dayOnlyReset}</Button>
          )}
          <Button type="button" variant="ghost" onClick={onClose}>{S.cancel}</Button>
          <Button type="submit" disabled={upsert.isPending}>{upsert.isPending ? S.saving : S.save}</Button>
        </div>
      </form>
    </Modal>
  );
}
