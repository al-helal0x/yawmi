// OWNER: Member 2 — «تم» و«تخطَّ» on the now card with «تراجع» (contracts/today_v2.md §1). No React: the store is passed in.
import type { CalEvent } from '@/shared/types/entities';
import type { EngineBlock } from './engine/types';
import { findOccurrence } from './engine/phase3';
import { availableActions, runOccurrence, type OccurrenceAction, type OccurrenceErrorKey, type OccurrenceInput } from './occurrenceUi';

export interface EventStore {
  save: (row: Partial<CalEvent> & Record<string, unknown>) => Promise<CalEvent>;
  remove: (id: string) => Promise<unknown>;
}

export type NowAction = Extract<OccurrenceAction, { type: 'finishNow' | 'skip' }>;
export type Undo = { added: string } | { previous: Record<string, unknown> & { id: string } };
export type NowOutcome = { ok: true; undo: Undo } | { ok: false; error: OccurrenceErrorKey };

/**
 * The routine block running at `now` that can still be marked, or null.
 * Same precedence as the engine's nowAndNext: the earliest non-generated block owns the minute.
 */
export function currentRoutineBlock(blocks: EngineBlock[], events: CalEvent[], now: Date, todayISO: string): EngineBlock | null {
  const t = now.getTime();
  const block = blocks
    .filter((b) => b.source !== 'generated' && Date.parse(b.start) <= t && t < Date.parse(b.end))
    .sort((a, b) => Date.parse(a.start) - Date.parse(b.start))[0];
  if (!block?.routineId) return null;
  const status = events.find((e) => e.id === block.eventId)?.status;
  return availableActions(todayISO, todayISO, status).skip ? block : null;
}

/** How to take one write back. `before` = the row as it was, or undefined when the write added it. */
export function undoFor(before: CalEvent | undefined, written: object, savedId: string): Undo {
  if (!before) return { added: savedId };
  // Every field the write touched goes back to its old value (a field that was absent goes back to empty).
  const old = before as unknown as Record<string, unknown>;
  const previous: Record<string, unknown> & { id: string } = { id: before.id };
  for (const key of Object.keys(written)) previous[key] = old[key] ?? (key === 'anchor_offset_min' ? 0 : null);
  return { previous };
}

/** Runs the existing per-date action and remembers how to put the rows back. */
export async function applyNowAction(inp: OccurrenceInput, action: NowAction, store: EventStore): Promise<NowOutcome> {
  const before = findOccurrence(inp.events, inp.routine.id, inp.dateISO);
  const r = runOccurrence(inp, action);
  if (!r.ok) return r;
  try {
    const saved = await store.save({ ...r.event });
    return { ok: true, undo: undoFor(before, r.event, saved.id) };
  } catch {
    return { ok: false, error: 'save_failed' };
  }
}

/** Soft-deletes an added row, or restores the previous values of an updated one. false = not saved, try again. */
export async function undoNowAction(undo: Undo, store: EventStore): Promise<boolean> {
  try {
    if ('added' in undo) await store.remove(undo.added);
    else await store.save(undo.previous as Partial<CalEvent> & Record<string, unknown>);
    return true;
  } catch {
    return false;
  }
}
