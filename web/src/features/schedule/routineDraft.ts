// OWNER: Member 2 — pure logic behind RoutineForm / copy-day (draft ⇄ routines row), unit-tested.
import type { Routine } from '@/shared/types/entities';
import type { BlockKind, EndMode, PrayerName, StartMode } from '@/shared/types/enums';
import { strings } from './strings';
import { p3 } from './strings.routinesP3';
import { DAY_OVERRIDE_KEYS, effectiveRoutine, parseDayOverrides, routineDays, setRoutineDays, writeDayOverride, type DayOverride, type DayOverrides } from './engine/phase3';

export interface RoutineDraft {
  title: string; kind: BlockKind; day_of_week: number;
  start_mode: StartMode; start_time: string; start_prayer: PrayerName; start_dir: 'before' | 'after'; start_offset: string;
  end_mode: EndMode; end_time: string; end_prayer: PrayerName; end_dir: 'before' | 'after'; end_offset: string; duration_min: string;
  place_id: string; companion_goal_id: string; color: string; active: boolean;
  /** Phase 3 (contract §2): ISO weekdays the ONE routine runs on (the weekday buttons). `day_of_week` stays the legacy/lowest day. */
  days: number[];
  /** Phase 3 (§3): '' = use settings.trip_margin_min, else minutes 0..120. Only meaningful for kind 'commute'. */
  margin: string;
  from_place_id: string; to_place_id: string;
  /** Phase 3 (§4): learn from actual finish times. */
  learn: boolean;
}
export type DraftErrors = Partial<Record<'title' | 'start_time' | 'end_time' | 'duration_min' | 'start_offset' | 'end_offset' | 'days' | 'margin' | 'route', string>>;

export const MARGIN_MAX_MIN = 60;

export const emptyDraft = (day: number): RoutineDraft => ({
  title: '', kind: 'other', day_of_week: day,
  start_mode: 'fixed', start_time: '', start_prayer: 'fajr', start_dir: 'after', start_offset: '0',
  end_mode: 'duration', end_time: '', end_prayer: 'fajr', end_dir: 'after', end_offset: '0', duration_min: '30',
  place_id: '', companion_goal_id: '', color: '', active: true,
  days: [day], margin: '', from_place_id: '', to_place_id: '', learn: true,
});

export function draftFromRoutine(r: Routine): RoutineDraft {
  return {
    title: r.title, kind: r.kind, day_of_week: r.day_of_week,
    start_mode: r.start_mode, start_time: r.start_time?.slice(0, 5) ?? '', start_prayer: r.start_prayer ?? 'fajr',
    start_dir: (r.start_offset_min ?? 0) < 0 ? 'before' : 'after', start_offset: String(Math.abs(r.start_offset_min ?? 0)),
    end_mode: r.end_mode, end_time: r.end_time?.slice(0, 5) ?? '', end_prayer: r.end_prayer ?? 'fajr',
    end_dir: (r.end_offset_min ?? 0) < 0 ? 'before' : 'after', end_offset: String(Math.abs(r.end_offset_min ?? 0)),
    duration_min: r.duration_min != null ? String(r.duration_min) : '',
    place_id: r.place_id ?? '', companion_goal_id: r.companion_goal_id ?? '', color: r.color ?? '', active: r.active,
    days: routineDays(r), margin: r.margin_min != null ? String(r.margin_min) : '',
    from_place_id: r.from_place_id ?? '', to_place_id: r.to_place_id ?? '', learn: r.learn !== false,
  };
}

const intIn = (s: string, lo: number, hi: number): number | null => {
  if (!/^\d+$/.test(s.trim())) return null;
  const n = Number(s);
  return n >= lo && n <= hi ? n : null;
};
const TIME = /^([01]?\d|2[0-3]):[0-5]\d$/;

export interface ValidateOptions {
  /** 'dayOnly' edits `day_overrides[w]`: the weekday set is not edited, so it is not validated. */
  scope?: 'all' | 'dayOnly';
}

export function validateDraft(d: RoutineDraft, opts: ValidateOptions = {}): DraftErrors {
  const E = strings.routineForm.errors;
  const e: DraftErrors = {};
  if (opts.scope !== 'dayOnly') {
    if (d.days.length === 0) e.days = p3.errors.days;
    if (d.kind === 'commute') {
      if (d.margin.trim() !== '' && intIn(d.margin, 0, MARGIN_MAX_MIN) === null) e.margin = p3.errors.margin;
      if (d.from_place_id && d.from_place_id === d.to_place_id) e.route = p3.errors.route;
    }
  }
  if (!d.title.trim()) e.title = E.title;
  if (d.start_mode === 'fixed' && !TIME.test(d.start_time)) e.start_time = E.startTime;
  if (d.start_mode === 'prayer_relative' && intIn(d.start_offset, 0, 600) === null) e.start_offset = E.offset;
  if (d.end_mode === 'fixed' && !TIME.test(d.end_time)) e.end_time = E.endTime;
  if (d.end_mode === 'prayer_relative' && intIn(d.end_offset, 0, 600) === null) e.end_offset = E.offset;
  if (d.end_mode === 'duration') {
    const n = intIn(d.duration_min, 1, 24 * 60);
    if (n === null || n <= 0) e.duration_min = E.duration;
  }
  return e;
}

const signed = (dir: 'before' | 'after', v: string) => (dir === 'before' ? -1 : 1) * Number(v);

/**
 * Row fields for `routines` (scope "all days" = the base fields). Fields that do not apply to the chosen mode are written as null / 0, never left stale.
 * Phase 3: `days_mask` / `day_of_week` / `day_overrides` come from the engine's `setRoutineDays` (unticking a day drops its override, contract §2).
 * `current` = the stored row's `day_overrides` (omit for a new routine).
 */
export function draftToPayload(d: RoutineDraft, sortOrder: number, current?: Pick<Routine, 'day_overrides'>) {
  const change = setRoutineDays(current ?? { day_overrides: {} }, d.days);
  const commute = d.kind === 'commute';
  return {
    title: d.title.trim(),
    kind: d.kind,
    day_of_week: change ? change.day_of_week : d.day_of_week,
    ...(change ? { days_mask: change.days_mask, day_overrides: change.day_overrides } : {}),
    sort_order: sortOrder,
    start_mode: d.start_mode,
    start_time: d.start_mode === 'fixed' ? d.start_time : null,
    start_prayer: d.start_mode === 'prayer_relative' ? d.start_prayer : null,
    start_offset_min: d.start_mode === 'prayer_relative' ? signed(d.start_dir, d.start_offset) : 0,
    end_mode: d.end_mode,
    end_time: d.end_mode === 'fixed' ? d.end_time : null,
    end_prayer: d.end_mode === 'prayer_relative' ? d.end_prayer : null,
    end_offset_min: d.end_mode === 'prayer_relative' ? signed(d.end_dir, d.end_offset) : 0,
    duration_min: d.end_mode === 'duration' ? Number(d.duration_min) : null,
    place_id: d.place_id || null,
    companion_goal_id: d.companion_goal_id || null,
    color: d.color || null,
    active: d.active,
    // Margin and route only apply to commute blocks; written as null otherwise, never left stale.
    margin_min: commute && d.margin.trim() !== '' ? Number(d.margin) : null,
    from_place_id: commute ? d.from_place_id || null : null,
    to_place_id: commute ? d.to_place_id || null : null,
    learn: d.learn,
  };
}

/** Keys the draft can write into `day_overrides[w]` (contract §2) — the single list lives in the engine. */
export type DayOnlyPatch = DayOverride;

/**
 * Scope "this weekday only": the `day_overrides` object to store, given the draft edited on top of the weekday's effective routine.
 * Only keys that differ from the routine's base fields are written; keys that match the base are removed from the override
 * (so editing back to the base value clears it). An unticked "active" writes `active:false` (pause this weekday only).
 */
export function draftToDayOverrides(d: RoutineDraft, routine: Routine, weekday: number): DayOverrides {
  const base = draftToPayload(draftFromRoutine(routine), 0) as unknown as Record<string, unknown>;
  const next = draftToPayload({ ...d, days: [weekday] }, 0) as unknown as Record<string, unknown>;
  const patch: Record<string, unknown> = {};
  for (const k of DAY_OVERRIDE_KEYS) patch[k] = next[k] === base[k] ? undefined : next[k];
  // routine.active is the base; the override can only pause this weekday (or, when the base is paused, nothing to resume per day).
  patch.active = d.active ? undefined : false;
  return writeDayOverride(routine.day_overrides, weekday, patch as DayOverride);
}

/** Draft for editing a single weekday: the routine's effective fields on `weekday`, with `active` reflecting the per-day pause. */
export function draftForWeekday(routine: Routine, weekday: number): RoutineDraft {
  const eff = effectiveRoutine(routine, weekday);
  const paused = parseDayOverrides(routine.day_overrides)[String(weekday)]?.active === false;
  return { ...draftFromRoutine(eff), days: routineDays(routine), active: routine.active && !paused };
}

/** Weekdays whose override would be lost if the selection changed to `days` (shown as a warning before saving). */
export function droppedOverrideDays(routine: Pick<Routine, 'day_overrides'> | undefined, days: number[]): number[] {
  if (!routine) return [];
  return Object.keys(parseDayOverrides(routine.day_overrides)).map(Number).filter((n) => !days.includes(n)).sort((a, b) => a - b);
}

/**
 * `after_previous` needs an earlier active routine on the same weekday. Returns the selected weekdays that have none
 * (a new routine, or one whose lowest day changed, goes last on each day).
 */
export function daysWithoutPrevious(all: Routine[], d: RoutineDraft, routine?: Routine): number[] {
  return d.days.filter((day) => {
    const others = all.filter((r) => r.id !== routine?.id && r.active && routineDays(r).includes(day));
    if (!routine || !routineDays(routine).includes(day)) return others.length === 0;
    return !others.some((r) => r.sort_order < routine.sort_order);
  });
}

export const sortRoutines = (a: Routine, b: Routine) => a.sort_order - b.sort_order || a.created_at.localeCompare(b.created_at);
export const nextSortOrder = (routines: Routine[], day: number) =>
  routines.filter((r) => routineDays(r).includes(day)).reduce((m, r) => Math.max(m, r.sort_order), 0) + 1;

/** After a reorder: rows whose sort_order must change so the day is numbered 1..n in the new order. */
export function reorderUpdates(ordered: Routine[]): { id: string; sort_order: number }[] {
  return ordered.flatMap((r, i) => (r.sort_order === i + 1 ? [] : [{ id: r.id, sort_order: i + 1 }]));
}
export function moveItem<T>(list: T[], from: number, to: number): T[] {
  if (from === to || from < 0 || to < 0 || from >= list.length || to >= list.length) return list;
  const out = list.slice();
  const [it] = out.splice(from, 1);
  out.splice(to, 0, it);
  return out;
}

/** New rows for copying `source` onto `targetDay` (ids/timestamps/owner are left to the data layer). */
export function copyPayloads(source: Routine[], targetDay: number, firstSortOrder: number) {
  return [...source].sort(sortRoutines).map((r, i) => ({
    title: r.title, kind: r.kind, day_of_week: targetDay, sort_order: firstSortOrder + i,
    start_mode: r.start_mode, start_time: r.start_time, start_prayer: r.start_prayer, start_offset_min: r.start_offset_min,
    end_mode: r.end_mode, end_time: r.end_time, end_prayer: r.end_prayer, end_offset_min: r.end_offset_min,
    duration_min: r.duration_min, place_id: r.place_id, companion_goal_id: r.companion_goal_id, color: r.color, active: r.active,
    // Phase 3: a copy is a single-day routine (no mask, no overrides) that keeps its trip/learning settings.
    margin_min: r.margin_min ?? null, from_place_id: r.from_place_id ?? null, to_place_id: r.to_place_id ?? null, learn: r.learn !== false,
  }));
}
