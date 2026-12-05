// OWNER: Member 2 (half A) — rule M: trip margins around every `commute` block. Contract §3. Pure.
import type { UserSettings } from '@/shared/types/entities';
import { DEFAULT_TRIP_MARGIN_MIN } from '@/shared/constants/phase3';
import { addMinutes } from '@/shared/lib/time';
import type { EngineBlock, Span } from './types';

type MarginSettings = Partial<Pick<UserSettings, 'trip_margin_min'>>;

/** m = routine.margin_min ?? settings.trip_margin_min (default 15). Never negative. */
export function effectiveMarginMin(block: Pick<EngineBlock, 'marginMin'>, settings: MarginSettings): number {
  const m = block.marginMin ?? settings.trip_margin_min ?? DEFAULT_TRIP_MARGIN_MIN;
  return Number.isFinite(m) && m > 0 ? Math.floor(m) : 0;
}

/**
 * RAW margin intervals: m minutes before the start and after the end of every commute block (routine or event).
 * They are not clipped here — `computeGaps` and `buildLedger` let every non-margin block and the day window win.
 * Margins are computed, never stored, and are not free time.
 */
export function marginSpans(blocks: Pick<EngineBlock, 'kind' | 'start' | 'end' | 'marginMin'>[], settings: MarginSettings): Span[] {
  const out: Span[] = [];
  for (const b of blocks) {
    if (b.kind !== 'commute') continue;
    const m = effectiveMarginMin(b, settings);
    if (m <= 0) continue;
    const s = new Date(b.start), e = new Date(b.end);
    if (!(e.getTime() > s.getTime())) continue;
    out.push({ start: addMinutes(s, -m), end: s }, { start: e, end: addMinutes(e, m) });
  }
  return out;
}
