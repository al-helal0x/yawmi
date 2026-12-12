// OWNER: Member 2 (half A) — rule A: the time ledger. Every minute of the window belongs to exactly one account. Contract §5. Pure.
import type { UserSettings } from '@/shared/types/entities';
import { MIN_GAP_MIN } from '@/shared/constants/phase4';
import { computeGaps } from './computeGaps';
import { marginSpans } from './margins';
import type { EngineBlock, Ledger } from './types';

const MIN_MS = 60000;

/**
 * Window = [dayStart .. dayEnd]. Accounts = block kinds + 'margin'. Overlaps: the earliest start wins (ties keep input order);
 * margins yield to every block. Gaps >= 15 min are free (usable = floor(min*(100-safety)/100)); shorter gaps are crumbs.
 * Invariant: sum(accounts) + free + crumbs = window length.
 */
export function buildLedger(
  blocks: EngineBlock[],
  dayStart: Date,
  dayEnd: Date,
  settings: Pick<UserSettings, 'safety_margin_pct'> & Partial<Pick<UserSettings, 'trip_margin_min'>>,
  minGapMin = MIN_GAP_MIN,
): Ledger {
  const lo = Math.round(dayStart.getTime() / MIN_MS), hi = Math.round(dayEnd.getTime() / MIN_MS);
  const windowMin = Math.max(0, hi - lo);
  const owner: (string | null)[] = new Array(windowMin).fill(null);
  const mins = (iso: string | Date) => Math.round((iso instanceof Date ? iso.getTime() : Date.parse(iso)) / MIN_MS);

  const ordered = blocks
    .map((b, i) => ({ b, i, s: mins(b.start), e: mins(b.end) }))
    .filter((x) => Number.isFinite(x.s) && Number.isFinite(x.e))
    .sort((a, b) => a.s - b.s || a.i - b.i);
  for (const { b, s, e } of ordered) {
    for (let m = Math.max(s, lo); m < Math.min(e, hi); m++) if (owner[m - lo] === null) owner[m - lo] = b.kind;
  }
  for (const sp of marginSpans(blocks, settings)) {
    for (let m = Math.max(mins(sp.start), lo); m < Math.min(mins(sp.end), hi); m++) if (owner[m - lo] === null) owner[m - lo] = 'margin';
  }

  const counts: Record<string, number> = {};
  let unowned = 0;
  for (const o of owner) { if (o === null) unowned++; else counts[o] = (counts[o] ?? 0) + 1; }
  const accounts = Object.fromEntries(Object.keys(counts).sort().map((k) => [k, counts[k]]));

  const gaps = computeGaps(blocks, dayStart, dayEnd, settings.safety_margin_pct, minGapMin, marginSpans(blocks, settings));
  const freeMin = gaps.reduce((s, g) => s + g.minutes, 0);
  const crumbsMin = unowned - freeMin;

  const margins: Ledger['margins'] = [];
  for (let i = 0; i < owner.length; ) {
    if (owner[i] !== 'margin') { i++; continue; }
    let j = i;
    while (j < owner.length && owner[j] === 'margin') j++;
    margins.push({ start: new Date((lo + i) * MIN_MS).toISOString(), end: new Date((lo + j) * MIN_MS).toISOString(), minutes: j - i });
    i = j;
  }

  const sum = Object.values(accounts).reduce((s, n) => s + n, 0);
  return { accounts, freeMin, crumbsMin, windowMin, balanced: sum + freeMin + crumbsMin === windowMin, gaps, margins };
}
