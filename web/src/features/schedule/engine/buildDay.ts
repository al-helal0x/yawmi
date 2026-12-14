// OWNER: Member 2 — glue around the engine: one call that yields blocks + gaps, plus timeline helpers.
import type { CalEvent, PrayerDay, Routine, UserSettings } from '@/shared/types/entities';
import type { Gap, ResolvedBlock } from '@/shared/types/engine';
import { resolveDay } from './resolveRoutines';
import { computeGaps, dayBounds } from './computeGaps';
import { marginSpans } from './margins';
import { buildLedger } from './ledger';
import { toISODate } from '@/shared/lib/time';
import { MIN_GAP_MIN, type PrayerKey } from '@/shared/constants/phase4';
import { computePrayerBlocks, prayerEngineBlocks, type PrayerBlock } from './prayerBlocks';
import type { EngineBlock, Ledger } from './types';

/** `blocks` are `EngineBlock`s (a `ResolvedBlock` plus margin/learning info); `gaps` already exclude trip margins (rule M). */
export interface DayResult {
  blocks: EngineBlock[]; gaps: Gap[]; dayStart: Date; dayEnd: Date; ledger: Ledger;
  /** Rule W (§4b): events of this local day with status 'skipped'. They occupy no time (not in blocks/gaps/ledger); the UI lists them struck-through. */
  skipped: CalEvent[];
  /** Rule P: the generated prayers (empty when `prayer_settings` is null); their visible parts are also in `blocks`. */
  prayers: PrayerBlock[];
  /** Prayers not generated because an explicit prayer block starts inside their legal time. */
  suppressed: PrayerKey[];
}

/** `prayer` may be undefined (not loaded / unavailable): prayer-relative routines are then skipped. */
export function buildDay(dateISO: string, routines: Routine[], events: CalEvent[], prayer: PrayerDay | undefined, settings: UserSettings): DayResult {
  const explicit = resolveDay(dateISO, routines, events, prayer as PrayerDay, settings);
  const { dayStart, dayEnd } = dayBounds(dateISO, prayer, settings);
  const { generated, suppressed } = computePrayerBlocks(dateISO, explicit, prayer, settings.prayer_settings, { start: dayStart, end: dayEnd });
  const blocks = [...explicit, ...prayerEngineBlocks(generated)].sort((a, b) => Date.parse(a.start) - Date.parse(b.start));
  const gaps = computeGaps(blocks, dayStart, dayEnd, settings.safety_margin_pct, MIN_GAP_MIN, marginSpans(blocks, settings));
  const skipped = events
    .filter((e) => !e.deleted_at && e.status === 'skipped' && toISODate(new Date(e.starts_at)) === dateISO)
    .sort((a, b) => a.starts_at.localeCompare(b.starts_at));
  return { blocks, gaps, dayStart, dayEnd, ledger: buildLedger(blocks, dayStart, dayEnd, settings), skipped, prayers: generated, suppressed };
}

export type TimelineItem = { type: 'block'; block: ResolvedBlock } | { type: 'gap'; gap: Gap };
const t = (iso: string) => new Date(iso).getTime();

/** Blocks and gaps interleaved by start time (blocks first on ties). */
export function buildTimeline(blocks: ResolvedBlock[], gaps: Gap[]): TimelineItem[] {
  const items: TimelineItem[] = [
    ...blocks.map((block) => ({ type: 'block' as const, block })),
    ...gaps.map((gap) => ({ type: 'gap' as const, gap })),
  ];
  return items.sort((a, b) => {
    const sa = t(a.type === 'block' ? a.block.start : a.gap.start);
    const sb = t(b.type === 'block' ? b.block.start : b.gap.start);
    return sa - sb || (a.type === 'block' ? -1 : 1) - (b.type === 'block' ? -1 : 1);
  });
}

/**
 * What is left of a gap at `now`: null when it already ended; the whole gap when it has not started;
 * otherwise the remainder (usable minutes re-derived with the safety margin).
 */
export function gapRemaining(gap: Gap, now: Date, safetyMarginPct: number): { minutes: number; usableMinutes: number; inProgress: boolean } | null {
  const end = t(gap.end), start = t(gap.start), n = now.getTime();
  if (n >= end) return null;
  if (n <= start) return { minutes: gap.minutes, usableMinutes: gap.usableMinutes, inProgress: false };
  const minutes = Math.floor((end - n) / 60000);
  return { minutes, usableMinutes: Math.floor((minutes * (100 - safetyMarginPct)) / 100), inProgress: true };
}

export interface DayTotals { freeMin: number; usableMin: number; commuteMin: number; blocksCount: number }
export function dayTotals(blocks: ResolvedBlock[], gaps: Gap[]): DayTotals {
  const commuteMin = blocks.filter((b) => b.kind === 'commute').reduce((s, b) => s + Math.max(0, Math.round((t(b.end) - t(b.start)) / 60000)), 0);
  return {
    freeMin: gaps.reduce((s, g) => s + g.minutes, 0),
    usableMin: gaps.reduce((s, g) => s + g.usableMinutes, 0),
    commuteMin,
    // Contract §8.3: generated prayer blocks are not counted (their minutes stay in the ledger and gaps).
    blocksCount: blocks.filter((b) => (b as EngineBlock).source !== 'generated').length,
  };
}
