// OWNER: Member 2 — the steps of the day (contracts/today_v2.md §2): every block except prayer and the road. Pure.
import type { CalEvent } from '@/shared/types/entities';
import type { BlockKind } from '@/shared/types/enums';
import type { EngineBlock } from './engine/types';

/** 'past' = over with nothing recorded: shown neutrally, without a mark or a label. */
export type StepStatus = 'done' | 'now' | 'upcoming' | 'skipped' | 'past';
export interface DayStep { key: string; title: string; start: string; end: string; status: StepStatus }

const isStep = (kind: BlockKind) => kind !== 'prayer' && kind !== 'commute';

export function daySteps(blocks: EngineBlock[], events: CalEvent[], skipped: CalEvent[], now: Date): DayStep[] {
  const t = now.getTime();
  const statusById = new Map(events.map((e) => [e.id, e.status]));
  const running: DayStep[] = blocks.filter((b) => isStep(b.kind)).map((b) => ({
    key: `${b.routineId ?? ''}|${b.eventId ?? ''}|${b.start}`,
    title: b.title, start: b.start, end: b.end,
    status: b.eventId && statusById.get(b.eventId) === 'done' ? 'done'
      : t < Date.parse(b.start) ? 'upcoming'
      : t < Date.parse(b.end) ? 'now' : 'past',
  }));
  // Skipped events take no time, so the engine lists them apart from the blocks.
  const left: DayStep[] = skipped.filter((e) => isStep(e.kind)).map((e) => ({
    key: e.id, title: e.title, start: e.starts_at, end: e.ends_at, status: 'skipped',
  }));
  return [...running, ...left].sort((a, b) => Date.parse(a.start) - Date.parse(b.start));
}
