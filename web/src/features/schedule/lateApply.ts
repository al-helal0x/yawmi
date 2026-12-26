// OWNER: Member 2 — «تأخرت» (contracts/today_v2.md §3): day blocks ⇄ the fields of late_shift.json, and the writes. The shift itself is `lateShift`.
import type { CalEvent } from '@/shared/types/entities';
import type { BlockKind } from '@/shared/types/enums';
import type { EngineBlock } from './engine/types';
import { findOccurrence } from './engine/phase3';
import { runOccurrence, type OccurrenceInput } from './occurrenceUi';
import { undoFor, undoNowAction, type EventStore, type Undo } from './nowActions';

const FIXED_KINDS: BlockKind[] = ['prayer', 'commute', 'university', 'course', 'work', 'sleep'];

export interface LateRow {
  id: string; start: number; end: number; fixed: boolean; status: 'planned' | 'done';   // minutes from today's midnight
  block: EngineBlock;
  canToggle: boolean;   // a generated block has no row to write an exception on
}
export interface LateChange { id: string; start: number; end: number }

const dayMinute = (iso: string, midnight: number) => Math.floor((Date.parse(iso) - midnight) / 60000);
export const minuteToDate = (todayISO: string, minute: number): Date => {
  const d = new Date(`${todayISO}T00:00:00`);
  d.setHours(0, minute, 0, 0);
  return d;
};

/** `toggled` = ids whose fixed/flexible default the owner flipped, for this time only. */
export function lateRows(blocks: EngineBlock[], events: CalEvent[], todayISO: string, toggled: ReadonlySet<string>): LateRow[] {
  const midnight = minuteToDate(todayISO, 0).getTime();
  return blocks.map((block) => {
    const id = `${block.routineId ?? ''}|${block.eventId ?? ''}|${block.start}`;
    const canToggle = block.source !== 'generated' && !!(block.routineId || block.eventId);
    const byDefault = !canToggle || !block.routineId || FIXED_KINDS.includes(block.kind);
    return {
      id, block, canToggle,
      start: dayMinute(block.start, midnight),
      end: dayMinute(block.end, midnight),
      fixed: canToggle && toggled.has(id) ? !byDefault : byDefault,
      status: events.find((e) => e.id === block.eventId)?.status === 'done' ? 'done' : 'planned',
    };
  });
}

type Ctx = Omit<OccurrenceInput, 'routine'>;

/** A routine gets the existing «تعديل هذا اليوم فقط» exception; a one-off event gets new times. Routines are never written. */
function writeFor(row: LateRow, change: LateChange, ctx: Ctx): { before: CalEvent | undefined; row: Partial<CalEvent> & Record<string, unknown> } | null {
  const starts = minuteToDate(ctx.dateISO, change.start);
  const ends = minuteToDate(ctx.dateISO, change.end);
  const times = { starts_at: starts.toISOString(), ends_at: ends.toISOString() };
  const { routineId, eventId } = row.block;
  if (routineId) {
    const routine = ctx.routines.find((r) => r.id === routineId);
    if (!routine) return null;
    const hhmm = (d: Date) => `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
    const r = runOccurrence({ ...ctx, routine }, { type: 'dayOnly', start: hhmm(starts), end: hhmm(ends) });
    return r.ok ? { before: findOccurrence(ctx.events, routineId, ctx.dateISO), row: { ...r.event, ...times } } : null;
  }
  const event = ctx.events.find((e) => e.id === eventId);
  return event ? { before: event, row: { ...event, ...times, anchor_prayer: null, anchor_offset_min: 0 } } : null;
}

/** Saves all changes, or none: a failure takes back what was already saved. The result is the single «تراجع». */
export async function applyLate(rows: LateRow[], changes: LateChange[], ctx: Ctx, store: EventStore): Promise<Undo[] | null> {
  const writes = changes.map((c) => {
    const row = rows.find((r) => r.id === c.id);
    return row ? writeFor(row, c, ctx) : null;
  });
  if (writes.some((w) => !w)) return null;
  const done: Undo[] = [];
  try {
    for (const w of writes) {
      const saved = await store.save(w!.row);
      done.push(undoFor(w!.before, w!.row, saved.id));
    }
    return done;
  } catch {
    await undoLate(done, store);
    return null;
  }
}

/** Returns the items that could not be taken back (empty = all restored). */
export async function undoLate(undos: Undo[], store: EventStore): Promise<Undo[]> {
  const left: Undo[] = [];
  for (const u of undos) if (!(await undoNowAction(u, store))) left.push(u);
  return left;
}
