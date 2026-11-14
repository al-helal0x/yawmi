// OWNER: Member 2 — pure logic behind RoutineForm / copy-day (draft ⇄ routines row), unit-tested.
import type { Routine } from '@/shared/types/entities';
import type { BlockKind, EndMode, PrayerName, StartMode } from '@/shared/types/enums';
import { strings } from './strings';

export interface RoutineDraft {
  title: string; kind: BlockKind; day_of_week: number;
  start_mode: StartMode; start_time: string; start_prayer: PrayerName; start_dir: 'before' | 'after'; start_offset: string;
  end_mode: EndMode; end_time: string; end_prayer: PrayerName; end_dir: 'before' | 'after'; end_offset: string; duration_min: string;
  place_id: string; companion_goal_id: string; color: string; active: boolean;
}
export type DraftErrors = Partial<Record<'title' | 'start_time' | 'end_time' | 'duration_min' | 'start_offset' | 'end_offset', string>>;

export const emptyDraft = (day: number): RoutineDraft => ({
  title: '', kind: 'other', day_of_week: day,
  start_mode: 'fixed', start_time: '', start_prayer: 'fajr', start_dir: 'after', start_offset: '0',
  end_mode: 'duration', end_time: '', end_prayer: 'fajr', end_dir: 'after', end_offset: '0', duration_min: '30',
  place_id: '', companion_goal_id: '', color: '', active: true,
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
  };
}

const intIn = (s: string, lo: number, hi: number): number | null => {
  if (!/^\d+$/.test(s.trim())) return null;
  const n = Number(s);
  return n >= lo && n <= hi ? n : null;
};
const TIME = /^([01]?\d|2[0-3]):[0-5]\d$/;

export function validateDraft(d: RoutineDraft): DraftErrors {
  const E = strings.routineForm.errors;
  const e: DraftErrors = {};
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

/** Row fields for `routines`. Fields that do not apply to the chosen mode are written as null / 0, never left stale. */
export function draftToPayload(d: RoutineDraft, sortOrder: number) {
  return {
    title: d.title.trim(),
    kind: d.kind,
    day_of_week: d.day_of_week,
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
  };
}

export const sortRoutines = (a: Routine, b: Routine) => a.sort_order - b.sort_order || a.created_at.localeCompare(b.created_at);
export const nextSortOrder = (routines: Routine[], day: number) =>
  routines.filter((r) => r.day_of_week === day).reduce((m, r) => Math.max(m, r.sort_order), 0) + 1;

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
  }));
}
