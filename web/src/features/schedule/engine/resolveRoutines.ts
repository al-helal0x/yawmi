// OWNER: Member 2 — resolveDay per contracts/algorithms.md §1.
// Pure function: no I/O. All math uses the device-local timezone (see shared/lib/time.ts).
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import type { PrayerName } from '@/shared/types/enums';
import { addMinutes, hhmmOn, isoDow, toISODate } from '@/shared/lib/time';
import { anchoredTimes, storedDurationMin } from './anchor';
import { dayOverrideOf, effectiveRoutine, routineAppliesOn } from './ruleR';
import { shiftApplies, shiftFor } from './learn';
import type { EngineBlock, ResolveOptions } from './types';

const HHMM = /^\d{1,2}:\d{2}/;

/** 'HH:MM' (or 'HH:MM:SS') -> Date on dateISO, or null when the value is missing/invalid. */
function timeOn(dateISO: string, hhmm: string | null | undefined): Date | null {
  if (!hhmm || !HHMM.test(hhmm)) return null;
  const d = hhmmOn(dateISO, hhmm.slice(0, 5).padStart(5, '0'));
  return Number.isNaN(d.getTime()) ? null : d;
}

function prayerOn(dateISO: string, prayer: PrayerDay | undefined, name: PrayerName | null): Date | null {
  if (!name || !prayer) return null;
  return timeOn(dateISO, prayer[name]);
}

interface Computed { routine: Routine; start: Date; end: Date; plannedEnd?: Date; shift: number }

/**
 * Resolve the chain of routine blocks for one day.
 * `after_previous` chains on the previous routine (by sort_order) even when that routine is
 * later hidden by an exception event, so hiding one block never shifts the others.
 * Invalid routines (missing time / prayer / duration, or after_previous with no previous)
 * are ignored; they never throw.
 */
export function resolveDay(
  dateISO: string,
  routines: Routine[],
  events: CalEvent[],
  prayer: PrayerDay,
  settings: UserSettings,
  opts: ResolveOptions = {},
): EngineBlock[] {
  void settings; // reserved by the contract signature; the day bounds are computed in computeGaps.ts
  const dow = isoDow(hhmmOn(dateISO, '12:00'));

  // Rule R (contract §2): the mask decides (legacy day_of_week when it is null/0); day_overrides[dow].active=false switches the day off.
  // Rule T (contract §3b): a routine with `anchor_routine_id` is a trip LEG glued to another routine. Legs never take part in the
  // normal chain (not in `after_previous`, not in the mask rule): they are derived from their anchor below.
  const isLeg = (r: Routine) => !!r.anchor_routine_id;
  const todays = routines
    .filter((r) => !r.deleted_at && !isLeg(r) && routineAppliesOn(r, dow))
    .sort((a, b) => a.sort_order - b.sort_order);
  const learnOn = opts.learn !== false;

  const computed: Computed[] = [];
  let prevEnd: Date | null = null;
  for (const base of todays) {
    const r = effectiveRoutine(base, dow); // routine fields shallow-merged with day_overrides[dow]
    let start: Date | null = null;
    if (r.start_mode === 'fixed') start = timeOn(dateISO, r.start_time);
    else if (r.start_mode === 'prayer_relative') {
      const p = prayerOn(dateISO, prayer, r.start_prayer);
      start = p ? addMinutes(p, r.start_offset_min ?? 0) : null;
    } else if (r.start_mode === 'after_previous') start = prevEnd;
    if (!start) continue;

    let end: Date | null = null;
    if (r.end_mode === 'fixed') end = timeOn(dateISO, r.end_time);
    else if (r.end_mode === 'prayer_relative') {
      const p = prayerOn(dateISO, prayer, r.end_prayer);
      end = p ? addMinutes(p, r.end_offset_min ?? 0) : null;
    } else if (r.end_mode === 'duration') {
      end = r.duration_min != null && r.duration_min > 0 ? addMinutes(start, r.duration_min) : null;
    }
    if (!end) continue;
    if (end.getTime() <= start.getTime()) end = addMinutes(end, 24 * 60); // crosses midnight

    // Rule L (contract §4): learned shift of the finish time, per (routine, weekday). Stored plans are never rewritten.
    let plannedEnd: Date | undefined;
    let shift = 0;
    if (learnOn && r.learn !== false) {
      // Only occurrences dated BEFORE the day being resolved count (contract §4): a later finish never rewrites an earlier day.
      const sh = shiftFor(r.id, dow, events.filter((e) => !e.deleted_at && toISODate(new Date(e.starts_at)) < dateISO));
      if (shiftApplies(true, sh, start.getTime(), end.getTime())) { plannedEnd = end; shift = sh; end = addMinutes(end, sh); }
    }

    computed.push({ routine: r, start, end, plannedEnd, shift });
    prevEnd = end;
  }

  // Events that start on this local day.
  const dayEvents = events.filter((e) => !e.deleted_at && toISODate(new Date(e.starts_at)) === dateISO);
  const hiddenRoutineIds = new Set(
    dayEvents.filter((e) => e.is_exception && e.routine_id).map((e) => e.routine_id as string),
  );

  const marginOf = new Map(routines.map((r) => [r.id, r.margin_min ?? null]));
  const blocks: EngineBlock[] = [];
  const visible = computed.filter((c) => !hiddenRoutineIds.has(c.routine.id));
  for (const c of visible) {
    blocks.push({
      routineId: c.routine.id,
      eventId: null,
      title: c.routine.title,
      kind: c.routine.kind,
      start: c.start.toISOString(),
      end: c.end.toISOString(),
      placeId: c.routine.place_id,
      companionGoalId: c.routine.companion_goal_id,
      marginMin: c.routine.margin_min ?? null,
      ...(c.plannedEnd ? { plannedEnd: c.plannedEnd.toISOString(), learnedShiftMin: c.shift } : {}),
    });
  }
  // Rule T: legs follow the anchor's EFFECTIVE times (weekday override + learned shift). Hidden when the anchor is hidden/skipped/missing
  // (an orphan, an anchor that is itself a leg, or one replaced by a `skipped` exception), when the leg is inactive or paused for this weekday, or when its own exception exists.
  const anchorsToday = new Map<string, { start: Date; end: Date }>(visible.map((c) => [c.routine.id, { start: c.start, end: c.end }]));
  // Rule T (§3b): when the anchor is replaced today by a `done` / `planned` exception, the legs glue to that event's effective times
  // (actual ?? planned). Only `skipped` (or no anchor at all) hides them.
  const baseIds = new Set(todays.map((r) => r.id));
  for (const e of dayEvents) {
    if (!e.is_exception || !e.routine_id || e.status === 'skipped' || !baseIds.has(e.routine_id)) continue;
    const s = new Date(e.actual_start_at ?? e.starts_at), en = new Date(e.actual_end_at ?? e.ends_at);
    if (Number.isFinite(s.getTime()) && Number.isFinite(en.getTime())) anchorsToday.set(e.routine_id, { start: s, end: en });
  }
  for (const leg of routines) {
    if (!isLeg(leg) || leg.deleted_at || !leg.active || hiddenRoutineIds.has(leg.id)) continue;
    const anchor = anchorsToday.get(leg.anchor_routine_id as string);
    if (!anchor || (leg.anchor_side !== 'before' && leg.anchor_side !== 'after')) continue;
    const ov = dayOverrideOf(leg, dow); // only `active` and `duration_min` are honoured on a leg
    if (ov?.active === false) continue;
    const dur = ov?.duration_min ?? leg.duration_min;
    if (dur == null || !(dur > 0)) continue;
    const start = leg.anchor_side === 'before' ? addMinutes(anchor.start, -dur) : anchor.end;
    const end = leg.anchor_side === 'before' ? anchor.start : addMinutes(anchor.end, dur);
    blocks.push({
      routineId: leg.id, eventId: null, title: leg.title, kind: leg.kind,
      start: start.toISOString(), end: end.toISOString(),
      placeId: leg.place_id, companionGoalId: leg.companion_goal_id, marginMin: leg.margin_min ?? null,
    });
  }
  for (const e of dayEvents) {
    // Rule W (contract §4b): ANY skipped event (exception or not) occupies no time: it is not a block. A skipped exception also hides its routine (above).
    if (e.status === 'skipped') continue;
    // Prayer-anchored events are recomputed from this day's prayer times (duration kept);
    // without prayer times the stored starts_at/ends_at are used as-is (§5).
    const anchored = e.anchor_prayer
      ? anchoredTimes(dateISO, prayer, e.anchor_prayer, e.anchor_offset_min, storedDurationMin(e.starts_at, e.ends_at))
      : null;
    // Display and ledger use actual_* ?? planned (contract §4).
    const start = e.actual_start_at ? new Date(e.actual_start_at) : (anchored?.start ?? new Date(e.starts_at));
    const end = e.actual_end_at ? new Date(e.actual_end_at) : (anchored?.end ?? new Date(e.ends_at));
    blocks.push({
      routineId: e.routine_id,
      eventId: e.id,
      title: e.title,
      kind: e.kind,
      start: start.toISOString(),
      end: end.toISOString(),
      placeId: e.place_id,
      companionGoalId: null,
      marginMin: e.routine_id ? (marginOf.get(e.routine_id) ?? null) : null,
      ...(e.actual_start_at || e.actual_end_at ? { isActual: true } : {}),
    });
  }

  return blocks.sort((a, b) => new Date(a.start).getTime() - new Date(b.start).getTime());
}
