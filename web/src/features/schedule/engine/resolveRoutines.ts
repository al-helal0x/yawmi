// OWNER: Member 2 — resolveDay per contracts/algorithms.md §1.
// Pure function: no I/O. All math uses the device-local timezone (see shared/lib/time.ts).
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import type { ResolvedBlock } from '@/shared/types/engine';
import type { PrayerName } from '@/shared/types/enums';
import { addMinutes, hhmmOn, isoDow, toISODate } from '@/shared/lib/time';
import { anchoredTimes, storedDurationMin } from './anchor';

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

interface Computed { routine: Routine; start: Date; end: Date }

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
): ResolvedBlock[] {
  void settings; // reserved by the contract signature; the day bounds are computed in computeGaps.ts
  const dow = isoDow(hhmmOn(dateISO, '12:00'));

  const todays = routines
    .filter((r) => r.active && !r.deleted_at && r.day_of_week === dow)
    .sort((a, b) => a.sort_order - b.sort_order);

  const computed: Computed[] = [];
  let prevEnd: Date | null = null;
  for (const r of todays) {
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

    computed.push({ routine: r, start, end });
    prevEnd = end;
  }

  // Events that start on this local day.
  const dayEvents = events.filter((e) => !e.deleted_at && toISODate(new Date(e.starts_at)) === dateISO);
  const hiddenRoutineIds = new Set(
    dayEvents.filter((e) => e.is_exception && e.routine_id).map((e) => e.routine_id as string),
  );

  const blocks: ResolvedBlock[] = [];
  for (const c of computed) {
    if (hiddenRoutineIds.has(c.routine.id)) continue;
    blocks.push({
      routineId: c.routine.id,
      eventId: null,
      title: c.routine.title,
      kind: c.routine.kind,
      start: c.start.toISOString(),
      end: c.end.toISOString(),
      placeId: c.routine.place_id,
      companionGoalId: c.routine.companion_goal_id,
    });
  }
  for (const e of dayEvents) {
    // A skipped exception only hides its routine block and adds nothing.
    if (e.is_exception && e.routine_id && e.status === 'skipped') continue;
    // Prayer-anchored events are recomputed from this day's prayer times (duration kept);
    // without prayer times the stored starts_at/ends_at are used as-is (§5).
    const anchored = e.anchor_prayer
      ? anchoredTimes(dateISO, prayer, e.anchor_prayer, e.anchor_offset_min, storedDurationMin(e.starts_at, e.ends_at))
      : null;
    blocks.push({
      routineId: e.routine_id,
      eventId: e.id,
      title: e.title,
      kind: e.kind,
      start: (anchored?.start ?? new Date(e.starts_at)).toISOString(),
      end: (anchored?.end ?? new Date(e.ends_at)).toISOString(),
      placeId: e.place_id,
      companionGoalId: null,
    });
  }

  return blocks.sort((a, b) => new Date(a.start).getTime() - new Date(b.start).getTime());
}
